import '../models/models.dart';

/// 첫 실행 시 제공되는 기본 어휘판.
///
/// 자폐 스펙트럼 아동용 기초 어휘로 구성. 이모지 + 텍스트 카드라서
/// 별도 이미지 라이선스 없이 배포 가능하고, 보호자가 사진으로 교체할 수 있다.
BoardData buildDefaultBoard() {
  CardItem card(String label, String emoji, int color, {String? speak}) =>
      CardItem(label: label, emoji: emoji, colorValue: color, speakText: speak);

  return BoardData(
    coreCards: [
      card('네', '⭕', AacPalette.social),
      card('아니요', '❌', AacPalette.social),
      card('주세요', '🙏', AacPalette.social),
      card('더', '➕', AacPalette.social, speak: '더 주세요'),
      card('도와주세요', '🆘', AacPalette.social),
      card('그만', '✋', AacPalette.social, speak: '그만 할래요'),
      card('좋아요', '👍', AacPalette.social),
      card('싫어요', '👎', AacPalette.social),
    ],
    categories: [
      Category(
        name: '먹을 것',
        emoji: '🍚',
        colorValue: AacPalette.noun,
        cards: [
          card('밥', '🍚', AacPalette.noun),
          card('물', '💧', AacPalette.noun),
          card('우유', '🥛', AacPalette.noun),
          card('주스', '🧃', AacPalette.noun),
          card('과자', '🍪', AacPalette.noun),
          card('빵', '🍞', AacPalette.noun),
          card('바나나', '🍌', AacPalette.noun),
          card('사과', '🍎', AacPalette.noun),
          card('아이스크림', '🍦', AacPalette.noun),
          card('배고파요', '😋', AacPalette.action),
          card('목말라요', '🥤', AacPalette.action),
          card('맛있어요', '😍', AacPalette.feeling),
        ],
      ),
      Category(
        name: '하고 싶어요',
        emoji: '⚽',
        colorValue: AacPalette.action,
        cards: [
          card('놀아요', '⚽', AacPalette.action, speak: '놀고 싶어요'),
          card('그려요', '🖍️', AacPalette.action, speak: '그림 그리고 싶어요'),
          card('노래해요', '🎵', AacPalette.action, speak: '노래 하고 싶어요'),
          card('책 읽어요', '📖', AacPalette.action, speak: '책 읽고 싶어요'),
          card('밖에 나가요', '🚗', AacPalette.action, speak: '밖에 나가고 싶어요'),
          card('영상 봐요', '📺', AacPalette.action, speak: '영상 보고 싶어요'),
          card('쉬어요', '🛏️', AacPalette.action, speak: '쉬고 싶어요'),
          card('화장실', '🚽', AacPalette.action, speak: '화장실 가고 싶어요'),
          card('안아주세요', '🤗', AacPalette.social),
        ],
      ),
      Category(
        name: '사람',
        emoji: '👩',
        colorValue: AacPalette.people,
        cards: [
          card('엄마', '👩', AacPalette.people),
          card('아빠', '👨', AacPalette.people),
          card('선생님', '🧑‍🏫', AacPalette.people),
          card('친구', '🧒', AacPalette.people),
          card('할머니', '👵', AacPalette.people),
          card('할아버지', '👴', AacPalette.people),
          card('나', '🙋', AacPalette.people),
        ],
      ),
      Category(
        name: '기분',
        emoji: '😊',
        colorValue: AacPalette.feeling,
        cards: [
          card('좋아요', '😊', AacPalette.feeling, speak: '기분이 좋아요'),
          card('슬퍼요', '😢', AacPalette.feeling),
          card('화나요', '😠', AacPalette.feeling),
          card('아파요', '🤕', AacPalette.feeling),
          card('무서워요', '😨', AacPalette.feeling),
          card('피곤해요', '😪', AacPalette.feeling),
          card('신나요', '🤩', AacPalette.feeling),
        ],
      ),
      Category(
        name: '장소',
        emoji: '🏠',
        colorValue: AacPalette.place,
        cards: [
          card('집', '🏠', AacPalette.place, speak: '집에 가고 싶어요'),
          card('학교', '🏫', AacPalette.place),
          card('놀이터', '🛝', AacPalette.place, speak: '놀이터 가고 싶어요'),
          card('병원', '🏥', AacPalette.place),
          card('마트', '🛒', AacPalette.place),
        ],
      ),
    ],
  );
}
