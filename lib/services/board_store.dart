import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../data/default_board.dart';
import '../models/models.dart';

/// 어휘판(JSON)과 카드 사진을 앱 로컬 저장소에 읽고 쓴다. 완전 오프라인.
class BoardStore {
  Directory? _docDir;

  Future<Directory> _documents() async {
    _docDir ??= await getApplicationDocumentsDirectory();
    return _docDir!;
  }

  Future<File> boardFile() async {
    final dir = await _documents();
    return File('${dir.path}${Platform.pathSeparator}board.json');
  }

  /// 보호자가 추가한 카드 사진이 저장되는 디렉터리.
  Future<Directory> imagesDir() async {
    final dir = await _documents();
    final images = Directory('${dir.path}${Platform.pathSeparator}images');
    if (!await images.exists()) {
      await images.create(recursive: true);
    }
    return images;
  }

  Future<BoardData> load() async {
    try {
      final file = await boardFile();
      if (!await file.exists()) {
        final board = buildDefaultBoard();
        await save(board);
        return board;
      }
      final json = jsonDecode(await file.readAsString());
      return BoardData.fromJson(json as Map<String, dynamic>);
    } catch (_) {
      // 파일 손상 시 기본 어휘판으로 복구 (기존 파일은 덮어쓰지 않고 백업).
      final file = await boardFile();
      if (await file.exists()) {
        try {
          await file.copy('${file.path}.corrupt');
        } catch (_) {}
      }
      final board = buildDefaultBoard();
      await save(board);
      return board;
    }
  }

  Future<void> save(BoardData board) async {
    final file = await boardFile();
    const encoder = JsonEncoder.withIndent('  ');
    await file.writeAsString(encoder.convert(board.toJson()));
  }

  /// 이미지 바이트를 images/ 디렉터리에 저장하고 파일명을 돌려준다.
  /// (ARASAAC 상징 다운로드 등)
  Future<String> importImageBytes(List<int> bytes,
      {String extension = '.png'}) async {
    final images = await imagesDir();
    final name = '${newId()}$extension';
    await File('${images.path}${Platform.pathSeparator}$name')
        .writeAsBytes(bytes);
    return name;
  }

  /// 외부 이미지 파일을 images/ 디렉터리로 복사하고 저장된 파일명을 돌려준다.
  Future<String> importImage(File source) async {
    final images = await imagesDir();
    final ext = source.path.contains('.')
        ? source.path.substring(source.path.lastIndexOf('.'))
        : '.jpg';
    final name = '${newId()}$ext';
    await source.copy('${images.path}${Platform.pathSeparator}$name');
    return name;
  }

  Future<File> imageFile(String name) async {
    final images = await imagesDir();
    return File('${images.path}${Platform.pathSeparator}$name');
  }

  /// 보호자가 녹음한 카드 음성이 저장되는 디렉터리.
  Future<Directory> soundsDir() async {
    final dir = await _documents();
    final sounds = Directory('${dir.path}${Platform.pathSeparator}sounds');
    if (!await sounds.exists()) {
      await sounds.create(recursive: true);
    }
    return sounds;
  }

  Future<File> soundFile(String name) async {
    final sounds = await soundsDir();
    return File('${sounds.path}${Platform.pathSeparator}$name');
  }

  /// 새 녹음 파일이 저장될 전체 경로와 파일명을 만든다.
  Future<(String path, String name)> newSoundPath() async {
    final sounds = await soundsDir();
    final name = '${newId()}.m4a';
    return ('${sounds.path}${Platform.pathSeparator}$name', name);
  }

  /// 어떤 카드도 참조하지 않는 이미지/녹음 파일 삭제.
  Future<void> pruneUnusedImages(BoardData board) async {
    await _pruneDir(await imagesDir(), board.referencedImages());
    await _pruneDir(await soundsDir(), board.referencedSounds());
  }

  Future<void> _pruneDir(Directory dir, Set<String> used) async {
    await for (final entity in dir.list()) {
      if (entity is File) {
        final name = entity.uri.pathSegments.last;
        if (!used.contains(name)) {
          try {
            await entity.delete();
          } catch (_) {}
        }
      }
    }
  }
}
