import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../models/models.dart';
import 'backup_service.dart';
import 'board_store.dart';
import 'stats_service.dart';

/// 어휘판이 바뀔 때 기기 문서 폴더에 자동으로 백업 zip을 남긴다.
///
/// - Android: 공용 `Documents/소담AAC/` 폴더(MediaStore). 앱을 삭제해도
///   백업 파일은 남으며, 파일 관리자·"백업 복원하기"에서 바로 보인다.
///   실패(구형 기기 등) 시 앱 내부 `backups/` 폴더로 대체.
/// - Windows 등 데스크톱: 사용자 문서 폴더의 `소담AAC/`.
///
/// 파일명은 `sodam_auto_YYYYMMDD_HH.zip` — 같은 시간대 편집은 한 파일에
/// 덮어쓰고, 최근 [keepCount]개만 남긴다. 통계 DB는 포함하지 않는다.
class AutoBackupService {
  AutoBackupService(this.store, this.stats);

  final BoardStore store;
  final StatsService stats;

  static const _channel = MethodChannel('aac/backup');
  static const keepCount = 12;
  static const _prefix = 'sodam_auto_';

  /// 연속 편집을 모아 한 번만 백업하기 위한 대기 시간.
  static const _debounce = Duration(seconds: 15);

  Timer? _timer;
  bool _running = false;

  /// 어휘판이 바뀔 때 호출. [_debounce] 안에 또 바뀌면 다시 기다린다.
  void schedule(BoardData Function() board) {
    _timer?.cancel();
    _timer = Timer(_debounce, () => backupNow(board()));
  }

  /// 지금 바로 백업한다. 실패해도 앱 동작에는 영향을 주지 않는다.
  Future<void> backupNow(BoardData board) async {
    if (_running) return;
    _running = true;
    try {
      final now = DateTime.now();
      final stamp = '${now.year}'
          '${now.month.toString().padLeft(2, '0')}'
          '${now.day.toString().padLeft(2, '0')}_'
          '${now.hour.toString().padLeft(2, '0')}';
      final name = '$_prefix$stamp.zip';

      // 스트리밍으로 임시 zip을 만들고 스트림 복사로 저장한다.
      final zipFile = await BackupService(store, stats)
          .buildZipFile(board, fileName: name);
      try {
        if (Platform.isAndroid &&
            await _saveViaMediaStore(name, zipFile.path)) {
          await _pruneMediaStore();
          return;
        }
        await _copyToLocalDir(name, zipFile);
      } finally {
        try {
          await zipFile.delete();
        } catch (_) {}
      }
    } catch (_) {
      // 자동 백업 실패는 조용히 넘어간다. 수동 백업 경로는 그대로 살아 있다.
    } finally {
      _running = false;
    }
  }

  Future<bool> _saveViaMediaStore(String name, String path) async {
    try {
      final saved = await _channel.invokeMethod<String>('saveFromPath', {
        'name': name,
        'path': path,
      });
      return saved != null;
    } catch (_) {
      return false;
    }
  }

  Future<void> _pruneMediaStore() async {
    try {
      final names = (await _channel.invokeListMethod<String>('list')) ?? [];
      for (final name in _staleNames(names)) {
        await _channel.invokeMethod<bool>('delete', {'name': name});
      }
    } catch (_) {}
  }

  /// 데스크톱 저장 위치 (Windows에서는 문서\소담AAC).
  /// Android에서 MediaStore가 실패했을 때는 앱 내부 backups/ 폴더.
  Future<Directory> _localDir() async {
    final docs = await getApplicationDocumentsDirectory();
    final sub = Platform.isAndroid ? 'backups' : '소담AAC';
    final dir = Directory('${docs.path}${Platform.pathSeparator}$sub');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<void> _copyToLocalDir(String name, File zipFile) async {
    final dir = await _localDir();
    await zipFile.copy('${dir.path}${Platform.pathSeparator}$name');
    final names = <String>[
      await for (final e in dir.list())
        if (e is File) e.uri.pathSegments.last,
    ];
    for (final stale in _staleNames(names)) {
      try {
        await File('${dir.path}${Platform.pathSeparator}$stale').delete();
      } catch (_) {}
    }
  }

  /// 자동 백업 파일 중 보관 개수를 넘긴 오래된 파일명 목록.
  /// 타임스탬프가 파일명에 고정 폭으로 들어 있어 이름순 = 시간순이다.
  List<String> _staleNames(List<String> names) {
    final backups = names.where((n) => n.startsWith(_prefix)).toList()
      ..sort();
    if (backups.length <= keepCount) return const [];
    return backups.sublist(0, backups.length - keepCount);
  }
}
