import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:sodam/models/models.dart';
import 'package:sodam/services/stats_service.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('탭/문장 기록과 집계', () async {
    final stats = StatsService(dbPathOverride: inMemoryDatabasePath);

    final water = CardItem(label: '물');
    final give = CardItem(label: '주세요');

    await stats.logTap(water, '먹을 것');
    await stats.logTap(water, '먹을 것');
    await stats.logTap(give, '핵심낱말');
    await stats.logSentence(2);
    await stats.logSentence(3);

    final week = StatsRange.lastDays(7);
    final summary = await stats.summary(week);
    expect(summary.tapCount, 3);
    expect(summary.sentenceCount, 2);
    expect(summary.avgSentenceLength, closeTo(2.5, 0.001));

    final top = await stats.topWords(week);
    expect(top.first.label, '물');
    expect(top.first.count, 2);

    final categories = await stats.categoryShares(week);
    expect(categories.first.label, '먹을 것');
    expect(categories.first.count, 2);

    final used = await stats.usedCardIds(week);
    expect(used, containsAll([water.id, give.id]));

    final daily = await stats.dailyCounts(StatsRange.lastDays(14));
    expect(daily.length, greaterThanOrEqualTo(14));
    expect(daily.last.count, 3); // 오늘

    // 직접 설정 기간: 오늘 하루만
    final now = DateTime.now();
    final todayOnly = StatsRange.days(now, now);
    expect(todayOnly.dayCount, 1);
    final todaySummary = await stats.summary(todayOnly);
    expect(todaySummary.tapCount, 3);

    // 과거 기간에는 기록이 없어야 한다
    final past = StatsRange.days(
      now.subtract(const Duration(days: 30)),
      now.subtract(const Duration(days: 20)),
    );
    final pastSummary = await stats.summary(past);
    expect(pastSummary.tapCount, 0);

    final csv = await stats.exportCsv();
    expect(csv, contains('물'));
    expect(csv.trim().split('\n').length, 6); // 헤더 + 5행

    await stats.reset();
    final after = await stats.summary(StatsRange.lastDays(7));
    expect(after.tapCount, 0);

    await stats.close();
  });

  test('다음 낱말 제안: 자주 이어 누른 카드를 순서대로 돌려준다', () async {
    final stats = StatsService(dbPathOverride: inMemoryDatabasePath);

    final water = CardItem(label: '물');
    final give = CardItem(label: '주세요');
    final more = CardItem(label: '더');

    // 물→주세요 3번, 물→더 2번, 물→(1번짜리는 제안 안 됨).
    for (var i = 0; i < 3; i++) {
      await stats.logTap(water, '먹을 것');
      await stats.logTap(give, '핵심낱말');
    }
    for (var i = 0; i < 2; i++) {
      await stats.logTap(water, '먹을 것');
      await stats.logTap(more, '핵심낱말');
    }
    final once = CardItem(label: '한번');
    await stats.logTap(water, '먹을 것');
    await stats.logTap(once, '기타');

    final suggested = await stats.suggestNext(water.id);
    expect(suggested, [give.id, more.id]); // 1번짜리 '한번'은 제외

    // 이어 누른 적 없는 카드는 제안이 없다.
    expect(await stats.suggestNext(once.id), isEmpty);

    // 캐시 없이 DB에서 새로 만들어도 같은 결과가 나와야 한다.
    await stats.close();
    final reopened = StatsService(dbPathOverride: inMemoryDatabasePath);
    // 인메모리 DB는 닫으면 사라지므로 새로 기록해 재구성 경로만 확인한다.
    await reopened.logTap(water, '먹을 것');
    await reopened.logTap(give, '핵심낱말');
    await reopened.logTap(water, '먹을 것');
    await reopened.logTap(give, '핵심낱말');
    // 캐시를 비워 DB 재구성 경로를 태운다.
    await reopened.reset();
    await reopened.logTap(water, '먹을 것');
    await reopened.logTap(give, '핵심낱말');
    await reopened.logTap(water, '먹을 것');
    await reopened.logTap(give, '핵심낱말');
    expect(await reopened.suggestNext(water.id), [give.id]);

    await reopened.close();
  });
}
