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

/// 조사 자동 삽입 대상 서술어: 서술어 → 앞말에 붙일 조사.
/// 예: [사과, 주세요] → "사과를 주세요", [엄마, 좋아요] → "엄마가 좋아요".
const Map<String, String> _predicateParticles = {
  // 목적어 (을/를)
  '주세요': '을/를',
  '먹어요': '을/를',
  '먹고 싶어요': '을/를',
  '먹을래요': '을/를',
  '마셔요': '을/를',
  '마시고 싶어요': '을/를',
  '봐요': '을/를',
  '볼래요': '을/를',
  '보고 싶어요': '을/를',
  '읽어요': '을/를',
  '읽고 싶어요': '을/를',
  '사 주세요': '을/를',
  '열어 주세요': '을/를',
  '틀어 주세요': '을/를',
  '갖고 싶어요': '을/를',
  '원해요': '을/를',
  // 주어 (이/가)
  '좋아요': '이/가',
  '싫어요': '이/가',
  '있어요': '이/가',
  '없어요': '이/가',
  '아파요': '이/가',
  '맛있어요': '이/가',
  '무서워요': '이/가',
  '필요해요': '이/가',
  // 장소 (에)
  '가요': '에',
  '갈래요': '에',
  '가고 싶어요': '에',
};

/// 조사를 붙이면 어색한 낱말들 (부사·대명사·감탄 등).
const Set<String> _noParticleWords = {
  '네', '아니요', '더', '또', '그만', '많이', '조금',
  '빨리', '천천히', '같이', '안', '못', '지금', '나중에',
  '이거', '저거', '그거', '여기', '저기', '거기',
  '나', '저', '너', '우리',
};

/// [word]에 조사를 붙여도 자연스러운 낱말(명사류)로 보이는지.
bool _canAttachParticle(String word) {
  if (word.isEmpty) return false;
  if (_noParticleWords.contains(word)) return false;
  // 서술어·용언으로 보이는 어미로 끝나면 붙이지 않는다.
  final last = word[word.length - 1];
  if ('요다까니자죠'.contains(last)) return false;
  // 마지막 글자가 한글이어야 받침 판별이 가능하다.
  final code = word.codeUnitAt(word.length - 1);
  return code >= 0xAC00 && code <= 0xD7A3;
}

/// 낱말 목록을 자연스러운 한 문장으로 잇는다.
///
/// - 쉼표 없이 띄어쓰기로 잇고,
/// - "을/를" 같은 조사 쌍 카드는 앞말에 받침에 맞는 형태로 붙이며,
///   예: [사과, 을/를, 주세요] → "사과를 주세요"
/// - 자주 쓰는 서술어 앞의 명사에는 조사를 자동으로 붙인다.
///   예: [사과, 주세요] → "사과를 주세요", [집, 가고 싶어요] → "집에 가고 싶어요"
String buildNaturalSentence(Iterable<String> tokens) {
  final words = <String>[];
  // 조사 카드로 이미 조사가 붙은 낱말의 인덱스 (자동 삽입에서 제외).
  final explicitlyMarked = <int>{};
  for (final raw in tokens) {
    final token = raw.trim();
    if (token.isEmpty) continue;
    final particle =
        resolveParticle(token, words.isEmpty ? null : words.last);
    if (particle != null) {
      words[words.length - 1] = words.last + particle;
      explicitlyMarked.add(words.length - 1);
    } else {
      words.add(token);
    }
  }

  // 서술어 앞 명사에 조사 자동 삽입.
  for (var i = 0; i + 1 < words.length; i++) {
    if (explicitlyMarked.contains(i)) continue;
    final particleKey = _predicateParticles[words[i + 1]];
    if (particleKey == null) continue;
    final word = words[i];
    // 붙일 대상이 없어 그대로 남은 조사 카드("을/를" 등)는 건너뛴다.
    if (word.contains('/')) continue;
    if (!_canAttachParticle(word)) continue;
    final particle =
        particleKey == '에' ? '에' : resolveParticle(particleKey, word);
    if (particle == null) continue;
    words[i] = word + particle;
  }

  return words.join(' ');
}
