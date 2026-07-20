import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';

/// 보호자가 녹음한 카드 음성 재생기.
class SoundPlayer {
  final AudioPlayer _player = AudioPlayer();

  Future<void> play(File file) async {
    try {
      await _player.stop();
      await _player.play(DeviceFileSource(file.path));
    } catch (_) {}
  }

  /// 재생이 끝날 때까지 기다린다 (문장 순차 재생용).
  Future<void> playAndWait(File file) async {
    try {
      await _player.stop();
      final done = Completer<void>();
      late final StreamSubscription<void> sub;
      sub = _player.onPlayerComplete.listen((_) {
        if (!done.isCompleted) done.complete();
      });
      await _player.play(DeviceFileSource(file.path));
      await done.future
          .timeout(const Duration(seconds: 30), onTimeout: () {});
      await sub.cancel();
    } catch (_) {}
  }

  Future<void> stop() async {
    try {
      await _player.stop();
    } catch (_) {}
  }
}
