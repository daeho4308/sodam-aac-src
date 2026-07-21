import 'dart:io';

import 'package:flutter/services.dart';

/// 화면 고정(앱 고정, Android 전용).
///
/// 고정하면 홈/뒤로 버튼으로 앱을 벗어날 수 없고, 화면이 자동으로 꺼지지
/// 않는다(전원 버튼으로는 끌 수 있음). 해제는 보호자 확인을 거친 설정
/// 화면의 해제 버튼으로 한다.
class PinningService {
  static const _channel = MethodChannel('aac/pinning');

  bool get isSupported => Platform.isAndroid;

  Future<bool> start() async {
    if (!isSupported) return false;
    try {
      return await _channel.invokeMethod<bool>('start') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> stop() async {
    if (!isSupported) return false;
    try {
      return await _channel.invokeMethod<bool>('stop') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> isPinned() async {
    if (!isSupported) return false;
    try {
      return await _channel.invokeMethod<bool>('isPinned') ?? false;
    } catch (_) {
      return false;
    }
  }
}
