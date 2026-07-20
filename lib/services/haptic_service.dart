import 'dart:io';

import 'package:flutter/services.dart';

/// 카드 탭 진동 피드백.
///
/// Android에서는 시스템 "터치 시 진동" 설정과 무관하게 동작하도록
/// 네이티브 Vibrator를 직접 호출하고, 실패하면 표준 햅틱으로 대체한다.
class HapticService {
  static const _channel = MethodChannel('aac/haptic');

  Future<void> tap() async {
    if (Platform.isAndroid) {
      try {
        final ok =
            await _channel.invokeMethod<bool>('vibrate', {'ms': 20});
        if (ok == true) return;
      } catch (_) {}
    }
    try {
      await HapticFeedback.lightImpact();
    } catch (_) {}
  }
}
