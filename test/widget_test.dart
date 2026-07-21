import 'package:flutter_test/flutter_test.dart';

import 'package:sodam/data/default_board.dart';
import 'package:sodam/models/models.dart';

void main() {
  group('BoardData JSON 직렬화', () {
    test('기본 어휘판이 JSON 왕복 후에도 동일하다', () {
      final board = buildDefaultBoard();
      final restored = BoardData.fromJson(board.toJson());

      expect(restored.coreCards.length, board.coreCards.length);
      expect(restored.categories.length, board.categories.length);
      for (var i = 0; i < board.categories.length; i++) {
        expect(restored.categories[i].name, board.categories[i].name);
        expect(
          restored.categories[i].cards.length,
          board.categories[i].cards.length,
        );
      }
      expect(restored.settings.gridColumns, board.settings.gridColumns);
    });

    test('speakText가 없으면 label을 말한다', () {
      final card = CardItem(label: '물');
      expect(card.speech, '물');

      final card2 = CardItem(label: '더', speakText: '더 주세요');
      expect(card2.speech, '더 주세요');
    });

    test('손상된 JSON 필드는 기본값으로 대체된다', () {
      final board = BoardData.fromJson(const {'version': 1});
      expect(board.categories, isEmpty);
      expect(board.coreCards, isEmpty);
      expect(board.settings.speakOnTap, true);
    });

    test("'안 돼요' 표시가 JSON 왕복 후에도 유지된다", () {
      final card = CardItem(label: '과자', blocked: true);
      final restored = CardItem.fromJson(card.toJson());
      expect(restored.blocked, true);

      // 필드가 없는 옛 백업에서는 기본값 false.
      final legacy = CardItem.fromJson(const {'label': '물'});
      expect(legacy.blocked, false);
    });

    test('보호자 PIN이 JSON 왕복 후에도 유지되고 기본값은 없음이다', () {
      final settings = AppSettings(parentPin: '1234');
      final restored = AppSettings.fromJson(settings.toJson());
      expect(restored.parentPin, '1234');

      final legacy = AppSettings.fromJson(const {});
      expect(legacy.parentPin, isNull);
    });

    test('referencedImages가 모든 카드의 이미지를 수집한다', () {
      final board = BoardData(
        coreCards: [CardItem(label: 'a', imageFile: '1.jpg')],
        categories: [
          Category(name: 'c', cards: [
            CardItem(label: 'b', imageFile: '2.jpg'),
            CardItem(label: 'd'),
          ]),
        ],
      );
      expect(board.referencedImages(), {'1.jpg', '2.jpg'});
    });
  });
}
