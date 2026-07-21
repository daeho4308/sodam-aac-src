import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/models.dart';
import 'board_store.dart';
import 'stats_service.dart';

/// 어휘판 전체(board.json + 카드 사진)를 zip 하나로 백업/복원한다.
///
/// 모바일에서는 공유 시트를 통해 Google Drive, 카카오톡 등 어디로든 저장할 수
/// 있고, 데스크톱에서는 저장 대화상자로 위치를 고른다. 복원은 파일 선택기로
/// zip을 고르면 된다. 별도 로그인 불필요.
class BackupService {
  BackupService(this.store, this.stats);

  final BoardStore store;
  final StatsService stats;

  static bool get _isDesktop =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  static const _channel = MethodChannel('aac/backup');

  /// 날짜 기반 기본 백업 파일명. 예: sodam_20260721_1530.zip
  static String defaultFileName() {
    final now = DateTime.now();
    final stamp = '${now.year}'
        '${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}_'
        '${now.hour.toString().padLeft(2, '0')}'
        '${now.minute.toString().padLeft(2, '0')}';
    return 'sodam_$stamp.zip';
  }

  /// 백업 zip 바이트를 만든다 (board.json + 카드 사진/녹음).
  ///
  /// [includeStats]가 true면 사용 통계 DB도 함께 담는다.
  Future<List<int>> buildZipBytes(BoardData board,
      {bool includeStats = false}) async {
    final archive = Archive();

    const encoder = JsonEncoder.withIndent('  ');
    final boardBytes = utf8.encode(encoder.convert(board.toJson()));
    archive.addFile(ArchiveFile('board.json', boardBytes.length, boardBytes));

    final imagesDir = await store.imagesDir();
    final used = board.referencedImages();
    await for (final entity in imagesDir.list()) {
      if (entity is File) {
        final name = entity.uri.pathSegments.last;
        if (!used.contains(name)) continue;
        final bytes = await entity.readAsBytes();
        archive.addFile(ArchiveFile('images/$name', bytes.length, bytes));
      }
    }

    final soundsDir = await store.soundsDir();
    final usedSounds = board.referencedSounds();
    await for (final entity in soundsDir.list()) {
      if (entity is File) {
        final name = entity.uri.pathSegments.last;
        if (!usedSounds.contains(name)) continue;
        final bytes = await entity.readAsBytes();
        archive.addFile(ArchiveFile('sounds/$name', bytes.length, bytes));
      }
    }

    if (includeStats) {
      // 열려 있는 연결을 닫아 파일이 완전한 상태로 복사되게 한다.
      await stats.close();
      final statsFile = File(await stats.dbFilePath());
      if (await statsFile.exists()) {
        final bytes = await statsFile.readAsBytes();
        archive.addFile(
            ArchiveFile(StatsService.dbFileName, bytes.length, bytes));
      }
    }

    return ZipEncoder().encode(archive)!;
  }

  /// 백업 zip을 기기 공용 문서 폴더(Documents/소담AAC)에 저장한다.
  /// 성공 시 표시용 경로("Documents/소담AAC/파일명"), 실패 시 null.
  /// Android 10(API 29) 미만은 지원하지 않는다.
  Future<String?> saveToPhone(BoardData board,
      {bool includeStats = false, required String fileName}) async {
    final zipBytes = await buildZipBytes(board, includeStats: includeStats);
    try {
      final saved = await _channel.invokeMethod<String>('save', {
        'name': fileName,
        'bytes': Uint8List.fromList(zipBytes),
      });
      if (saved == null) return null;
      return 'Documents/소담AAC/$saved';
    } catch (_) {
      return null;
    }
  }

  /// 백업 zip을 만들어 공유 시트(모바일) 또는 저장 대화상자(데스크톱)를 띄운다.
  Future<void> exportAndShare(BoardData board,
      {bool includeStats = false}) async {
    final zipBytes = await buildZipBytes(board, includeStats: includeStats);
    final fileName = defaultFileName();

    if (_isDesktop) {
      final savePath = await FilePicker.platform.saveFile(
        dialogTitle: '백업 저장',
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: ['zip'],
      );
      if (savePath == null) return; // 사용자가 취소
      await File(savePath).writeAsBytes(zipBytes);
      return;
    }

    final tempDir = await getTemporaryDirectory();
    final zipFile =
        File('${tempDir.path}${Platform.pathSeparator}$fileName');
    await zipFile.writeAsBytes(zipBytes);

    await Share.shareXFiles(
      [XFile(zipFile.path, mimeType: 'application/zip')],
      subject: '소담 AAC 백업 ($fileName)',
    );
  }

  /// zip 파일을 골라 어휘판을 복원한다. 성공 시 새 BoardData, 취소 시 null.
  ///
  /// zip이 유효하지 않으면 [FormatException]을 던지고 기존 데이터는 건드리지
  /// 않는다.
  Future<BoardData?> pickAndRestore() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['zip'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return null;

    final picked = result.files.single;
    final bytes = picked.bytes ??
        (picked.path != null ? await File(picked.path!).readAsBytes() : null);
    if (bytes == null) {
      throw const FormatException('파일을 읽을 수 없습니다.');
    }
    return restoreFromBytes(bytes);
  }

  /// zip 바이트로 어휘판을 복원한다 (파일 선택·Drive 다운로드 공용).
  ///
  /// zip이 유효하지 않으면 [FormatException]을 던지고 기존 데이터는 건드리지
  /// 않는다.
  Future<BoardData> restoreFromBytes(List<int> bytes) async {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      throw const FormatException('zip 파일이 아니거나 손상되었습니다.');
    }

    final boardEntry = archive.findFile('board.json');
    if (boardEntry == null) {
      throw const FormatException('백업 파일이 아닙니다 (board.json 없음).');
    }

    final BoardData board;
    try {
      final json =
          jsonDecode(utf8.decode(boardEntry.content as List<int>));
      board = BoardData.fromJson(json as Map<String, dynamic>);
    } catch (_) {
      throw const FormatException('백업 데이터 형식이 올바르지 않습니다.');
    }

    // 검증이 끝난 뒤에만 실제 파일을 교체한다.
    final imagesDir = await store.imagesDir();
    final soundsDir = await store.soundsDir();
    for (final entry in archive.files) {
      if (!entry.isFile) continue;
      final Directory targetDir;
      final String name;
      if (entry.name.startsWith('images/')) {
        targetDir = imagesDir;
        name = entry.name.substring('images/'.length);
      } else if (entry.name.startsWith('sounds/')) {
        targetDir = soundsDir;
        name = entry.name.substring('sounds/'.length);
      } else {
        continue;
      }
      if (name.isEmpty || name.contains('/') || name.contains('..')) continue;
      final file =
          File('${targetDir.path}${Platform.pathSeparator}$name');
      await file.writeAsBytes(entry.content as List<int>);
    }

    // 백업에 통계가 들어 있으면 자동으로 함께 복원한다. 없으면 기존 통계 유지.
    final statsEntry = archive.findFile(StatsService.dbFileName);
    if (statsEntry != null) {
      await stats.close();
      final statsFile = File(await stats.dbFilePath());
      await statsFile.writeAsBytes(statsEntry.content as List<int>);
    }

    await store.save(board);
    await store.pruneUnusedImages(board);
    return board;
  }
}
