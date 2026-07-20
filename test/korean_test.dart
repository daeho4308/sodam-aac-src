import 'package:flutter_test/flutter_test.dart';

import 'package:sodam/utils/korean.dart';

void main() {
  group('받침 판별', () {
    test('받침 있는 단어', () {
      expect(hasBatchim('물'), true);
      expect(hasBatchim('선생님'), true);
      expect(hasBatchim('밥'), true);
    });

    test('받침 없는 단어', () {
      expect(hasBatchim('사과'), false);
      expect(hasBatchim('엄마'), false);
      expect(hasBatchim('우유'), false);
    });

    test('문장부호는 건너뛰고 마지막 한글로 판별', () {
      expect(hasBatchim('물!'), true);
      expect(hasBatchim('사과?'), false);
    });

    test('ㄹ받침 판별', () {
      expect(hasRieulBatchim('물'), true);
      expect(hasRieulBatchim('학교'), false);
      expect(hasRieulBatchim('밥'), false);
    });
  });

  group('조사 선택', () {
    test('을/를', () {
      expect(resolveParticle('을/를', '물'), '을');
      expect(resolveParticle('을/를', '사과'), '를');
    });

    test('이/가', () {
      expect(resolveParticle('이/가', '선생님'), '이');
      expect(resolveParticle('이/가', '엄마'), '가');
    });

    test('으로/로: ㄹ받침과 무받침은 "로"', () {
      expect(resolveParticle('으로/로', '집'), '으로');
      expect(resolveParticle('으로/로', '학교'), '로');
      expect(resolveParticle('으로/로', '지하철'), '로');
    });

    test('조사 카드가 아니면 null', () {
      expect(resolveParticle('주세요', '물'), null);
      expect(resolveParticle('을/를', null), null);
    });
  });

  group('자연스러운 문장 만들기', () {
    test('쉼표 없이 띄어쓰기로 잇는다', () {
      expect(buildNaturalSentence(['엄마', '아빠']), '엄마 아빠');
    });

    test('조사 쌍 카드를 앞말에 붙인다', () {
      expect(buildNaturalSentence(['사과', '을/를', '주세요']), '사과를 주세요');
      expect(buildNaturalSentence(['물', '을/를', '주세요']), '물을 주세요');
      expect(buildNaturalSentence(['엄마', '이/가', '좋아요']), '엄마가 좋아요');
    });

    test('맨 앞의 조사 카드는 그대로 둔다', () {
      expect(buildNaturalSentence(['을/를', '주세요']), '을/를 주세요');
    });

    test('빈 토큰은 무시한다', () {
      expect(buildNaturalSentence(['물', '', '주세요']), '물을 주세요');
    });
  });

  group('조사 자동 삽입', () {
    test('서술어 앞 명사에 목적격 조사를 붙인다', () {
      expect(buildNaturalSentence(['사과', '주세요']), '사과를 주세요');
      expect(buildNaturalSentence(['물', '주세요']), '물을 주세요');
      expect(buildNaturalSentence(['빵', '먹고 싶어요']), '빵을 먹고 싶어요');
    });

    test('주격 조사를 붙인다', () {
      expect(buildNaturalSentence(['엄마', '좋아요']), '엄마가 좋아요');
      expect(buildNaturalSentence(['배', '아파요']), '배가 아파요');
    });

    test('장소 조사 "에"를 붙인다', () {
      expect(buildNaturalSentence(['집', '가고 싶어요']), '집에 가고 싶어요');
      expect(
          buildNaturalSentence(['화장실', '가고 싶어요']), '화장실에 가고 싶어요');
    });

    test('부사·감탄에는 붙이지 않는다', () {
      expect(buildNaturalSentence(['더', '주세요']), '더 주세요');
      expect(buildNaturalSentence(['빨리', '주세요']), '빨리 주세요');
    });

    test('서술어 뒤 서술어에는 붙이지 않는다', () {
      expect(buildNaturalSentence(['배고파요', '주세요']), '배고파요 주세요');
    });

    test('조사 카드가 이미 있으면 중복 삽입하지 않는다', () {
      expect(buildNaturalSentence(['사과', '을/를', '주세요']), '사과를 주세요');
    });

    test('세 낱말 문장', () {
      expect(buildNaturalSentence(['엄마', '물', '주세요']), '엄마 물을 주세요');
    });
  });
}
