import 'dart:async';

import 'package:flutter_tts/flutter_tts.dart';

import '../models/models.dart';

/// 기기에 설치된 TTS 목소리 하나.
class TtsVoice {
  const TtsVoice({required this.name, required this.locale});

  final String name;
  final String locale;
}

/// 기기 내장 TTS 엔진으로 한국어 음성을 출력한다.
///
/// 삼성/구글 TTS의 한국어 음성은 오프라인 다운로드를 지원하므로
/// 인터넷 연결 없이 동작한다.
class TtsService {
  final FlutterTts _tts = FlutterTts();
  bool _koreanAvailable = true;

  bool get koreanAvailable => _koreanAvailable;

  /// 플랫폼별로 미구현 기능이 있어도 앱이 멈추지 않도록 모든 호출을 감싼다.
  Future<void> _guard(Future<dynamic> Function() action) async {
    try {
      await action();
    } catch (_) {}
  }

  Future<void> init(AppSettings settings) async {
    try {
      final available = await _tts.isLanguageAvailable('ko-KR');
      _koreanAvailable = available == true;
    } catch (_) {
      // isLanguageAvailable 미구현 플랫폼(예: Windows)에서는 일단 시도한다.
      _koreanAvailable = true;
    }
    await _guard(() => _tts.setLanguage('ko-KR'));
    await applySettings(settings);
  }

  Future<void> applySettings(AppSettings settings) async {
    await _guard(() => _tts.setSpeechRate(settings.ttsRate));
    await _guard(() => _tts.setPitch(settings.ttsPitch));
    if (settings.ttsVoiceName != null && settings.ttsVoiceLocale != null) {
      await _guard(() => _tts.setVoice({
            'name': settings.ttsVoiceName!,
            'locale': settings.ttsVoiceLocale!,
          }));
    }
  }

  /// 기기에 설치된 한국어 목소리 목록. 지원하지 않는 플랫폼이면 빈 목록.
  Future<List<TtsVoice>> koreanVoices() async {
    try {
      final voices = await _tts.getVoices as List<dynamic>?;
      if (voices == null) return [];
      final result = <TtsVoice>[];
      for (final voice in voices) {
        final map = Map<Object?, Object?>.from(voice as Map);
        final name = map['name']?.toString() ?? '';
        final locale = map['locale']?.toString() ?? '';
        if (name.isEmpty) continue;
        if (locale.toLowerCase().startsWith('ko') ||
            name.toLowerCase().contains('korean')) {
          result.add(TtsVoice(name: name, locale: locale));
        }
      }
      result.sort((a, b) => a.name.compareTo(b.name));
      return result;
    } catch (_) {
      return [];
    }
  }

  Future<void> speak(String text) async {
    if (text.trim().isEmpty) return;
    await _guard(() => _tts.stop());
    await _guard(() => _tts.speak(text));
  }

  /// 말하기가 끝날 때까지 기다린다 (녹음/TTS 혼합 문장 재생용).
  /// 완료 신호가 안 오는 플랫폼을 대비해 타임아웃을 둔다.
  Future<void> speakAndWait(String text) async {
    if (text.trim().isEmpty) return;
    final done = Completer<void>();
    _tts.setCompletionHandler(() {
      if (!done.isCompleted) done.complete();
    });
    _tts.setCancelHandler(() {
      if (!done.isCompleted) done.complete();
    });
    await _guard(() => _tts.speak(text));
    await done.future
        .timeout(const Duration(seconds: 15), onTimeout: () {});
  }

  Future<void> stop() => _guard(() => _tts.stop());
}
