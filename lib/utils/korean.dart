/// 한국어 문장 다듬기: 받침에 따른 조사 자동 선택.
library;

/// 마지막 글자가 받침 있는 한글 음절인지.
bool hasBatchim(String word) {
  final char = _lastHangul(word);
  if (char == null) return false;
  return (char - 0xAC00) % 28 != 0;
}

/// 마지막 글자의 받침이 ㄹ인지 (으로/로 선택에 필요).
bool hasRieulBatchim(String word) {
  final char = _lastHangul(word);
  if (char == null) return false;
  return (char - 0xAC00) % 28 == 8; // 종성 인덱스 8 = ㄹ
}

int? _lastHangul(String word) {
  for (var i = word.length - 1; i >= 0; i--) {
    final code = word.codeUnitAt(i);
    if (code >= 0xAC00 && code <= 0xD7A3) return code;
    // 한글이 아닌 문자(문장부호 등)는 건너뛴다.
  }
  return null;
}

/// "을/를" 형태의 조사 쌍 카드: [받침 있을 때, 받침 없을 때].
const Map<String, List<String>> _particlePairs = {
  '이/가': ['이', '가'],
  '가/이': ['이', '가'],
  '을/를': ['을', '를'],
  '를/을': ['을', '를'],
  '은/는': ['은', '는'],
  '는/은': ['은', '는'],
  '과/와': ['과', '와'],
  '와/과': ['과', '와'],
  '아/야': ['아', '야'],
  '야/아': ['아', '야'],
  '이에요/예요': ['이에요', '예요'],
  '예요/이에요': ['이에요', '예요'],
};

/// [token]이 조사 쌍 카드라면 [previousWord]의 받침에 맞는 형태를 돌려준다.
/// 조사 카드가 아니면 null.
String? resolveParticle(String token, String? previousWord) {
  if (previousWord == null) return null;

  // 으로/로: 받침이 없거나 ㄹ받침이면 "로", 그 외 받침은 "으로".
  if (token == '으로/로' || token == '로/으로') {
    return hasBatchim(previousWord) && !hasRieulBatchim(previousWord)
        ? '으로'
        : '로';
  }

  final pair = _particlePairs[token];
  if (pair == null) return null;
  return hasBatchim(previousWord) ? pair[0] : pair[1];
}

/// 낱말 목록을 자연스러운 한 문장으로 잇는다.
///
/// - 쉼표 없이 띄어쓰기로 잇고,
/// - "을/를" 같은 조사 쌍 카드는 앞말에 받침에 맞는 형태로 붙인다.
///   예: [사과, 을/를, 주세요] → "사과를 주세요"
String buildNaturalSentence(Iterable<String> tokens) {
  final words = <String>[];
  for (final raw in tokens) {
    final token = raw.trim();
    if (token.isEmpty) continue;
    final particle =
        resolveParticle(token, words.isEmpty ? null : words.last);
    if (particle != null) {
      words[words.length - 1] = words.last + particle;
    } else {
      words.add(token);
    }
  }
  return words.join(' ');
}
