import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../models/models.dart';

/// 기간 요약.
class StatsSummary {
  const StatsSummary({
    required this.tapCount,
    required this.sentenceCount,
    required this.avgSentenceLength,
  });

  final int tapCount;
  final int sentenceCount;
  final double avgSentenceLength;
}

class LabelCount {
  const LabelCount(this.label, this.count);

  final String label;
  final int count;
}

class DailyCount {
  const DailyCount(this.day, this.count);

  /// 자정 기준 날짜.
  final DateTime day;
  final int count;
}

/// 주별 평균 문장 길이 (언어 발달 추이 지표).
class WeeklyAvg {
  const WeeklyAvg(this.weekStart, this.average, this.count);

  /// 그 주 월요일.
  final DateTime weekStart;
  final double average;
  final int count;
}

/// 통계 조회 기간: [start] 이상 [endExclusive] 미만.
class StatsRange {
  StatsRange(this.start, this.endExclusive);

  /// 최근 [days]일 (지금 이 순간까지).
  factory StatsRange.lastDays(int days) {
    final now = DateTime.now();
    return StatsRange(
      now.subtract(Duration(days: days)),
      now.add(const Duration(minutes: 1)),
    );
  }

  /// 달력 날짜 기준 [startDay] 0시 ~ [endDay] 하루 끝.
  factory StatsRange.days(DateTime startDay, DateTime endDay) {
    final start = DateTime(startDay.year, startDay.month, startDay.day);
    final end = DateTime(endDay.year, endDay.month, endDay.day)
        .add(const Duration(days: 1));
    return StatsRange(start, end);
  }

  final DateTime start;
  final DateTime endExclusive;

  int get startMs => start.millisecondsSinceEpoch;
  int get endMs => endExclusive.millisecondsSinceEpoch;

  /// 기간에 걸친 달력 날짜 수 (시작일과 마지막 날 모두 포함).
  int get dayCount {
    final firstDay = DateTime(start.year, start.month, start.day);
    final endInstant =
        endExclusive.subtract(const Duration(milliseconds: 1));
    final lastDay =
        DateTime(endInstant.year, endInstant.month, endInstant.day);
    final days = lastDay.difference(firstDay).inDays + 1;
    return days < 1 ? 1 : days;
  }
}

/// 사용 빈도 통계: 카드 탭/문장 재생을 로컬 SQLite에 기록한다.
///
/// - 기기 밖으로 전송하지 않는다 (아동 데이터).
/// - 보관 기간 1년, 오래된 기록은 자동 삭제.
class StatsService {
  StatsService({this.dbPathOverride});

  /// 테스트용 경로 재정의 (예: inMemoryDatabasePath).
  final String? dbPathOverride;

  static const retentionDays = 365;
  static const dbFileName = 'stats.db';

  /// 다음 낱말 제안: 이 시간 안에 이어 누른 두 카드를 연속 쌍으로 본다.
  static const bigramWindow = Duration(seconds: 60);

  /// 다음 낱말 제안에 쓰는 기록 기간 (오래된 습관보다 요즘 패턴 반영).
  static const bigramDays = 90;

  Database? _db;

  /// 연속 쌍 집계 캐시: 앞 카드 id → (다음 카드 id → 횟수).
  /// 처음 필요할 때 DB에서 만들고, 이후에는 탭마다 증분 갱신한다.
  Map<String, Map<String, int>>? _bigrams;
  String? _bigramLastCardId;
  int? _bigramLastTs;

  Future<String> dbFilePath() async {
    if (dbPathOverride != null) return dbPathOverride!;
    final dir = await getApplicationDocumentsDirectory();
    return p.join(dir.path, dbFileName);
  }

  Future<Database> _database() async {
    if (_db != null) return _db!;
    final path = await dbFilePath();
    _db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE events(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            ts INTEGER NOT NULL,
            type TEXT NOT NULL,
            card_id TEXT,
            label TEXT,
            category TEXT,
            word_count INTEGER
          )
        ''');
        await db.execute('CREATE INDEX idx_events_ts ON events(ts)');
      },
    );
    await _prune();
    return _db!;
  }

  /// 복원 등으로 DB 파일을 교체하기 전에 호출한다.
  Future<void> close() async {
    await _db?.close();
    _db = null;
    _bigrams = null;
  }

  Future<void> _prune() async {
    final cutoff = DateTime.now()
        .subtract(const Duration(days: retentionDays))
        .millisecondsSinceEpoch;
    await _db?.delete('events', where: 'ts < ?', whereArgs: [cutoff]);
  }

  Future<void> logTap(CardItem card, String categoryName) async {
    final ts = DateTime.now().millisecondsSinceEpoch;
    // 연속 쌍 캐시 증분 갱신 (캐시가 아직 없으면 나중에 DB에서 통째로 만든다).
    if (_bigrams != null &&
        _bigramLastCardId != null &&
        _bigramLastCardId != card.id &&
        _bigramLastTs != null &&
        ts - _bigramLastTs! <= bigramWindow.inMilliseconds) {
      final next = _bigrams!.putIfAbsent(_bigramLastCardId!, () => {});
      next[card.id] = (next[card.id] ?? 0) + 1;
    }
    _bigramLastCardId = card.id;
    _bigramLastTs = ts;

    try {
      final db = await _database();
      await db.insert('events', {
        'ts': ts,
        'type': 'tap',
        'card_id': card.id,
        'label': card.label,
        'category': categoryName,
      });
    } catch (_) {
      // 통계 기록 실패가 의사소통을 막으면 안 된다.
    }
  }

  Future<void> logSentence(int wordCount) async {
    try {
      final db = await _database();
      await db.insert('events', {
        'ts': DateTime.now().millisecondsSinceEpoch,
        'type': 'sentence',
        'word_count': wordCount,
      });
    } catch (_) {}
  }

  Future<StatsSummary> summary(StatsRange range) async {
    final db = await _database();
    final tap = Sqflite.firstIntValue(await db.rawQuery(
            'SELECT COUNT(*) FROM events WHERE type = ? AND ts >= ? AND ts < ?',
            ['tap', range.startMs, range.endMs])) ??
        0;
    final sentence = Sqflite.firstIntValue(await db.rawQuery(
            'SELECT COUNT(*) FROM events WHERE type = ? AND ts >= ? AND ts < ?',
            ['sentence', range.startMs, range.endMs])) ??
        0;
    final avgRows = await db.rawQuery(
        'SELECT AVG(word_count) AS avg FROM events '
        'WHERE type = ? AND ts >= ? AND ts < ?',
        ['sentence', range.startMs, range.endMs]);
    final avg = (avgRows.first['avg'] as num?)?.toDouble() ?? 0;
    return StatsSummary(
      tapCount: tap,
      sentenceCount: sentence,
      avgSentenceLength: avg,
    );
  }

  Future<List<LabelCount>> topWords(StatsRange range,
      {int limit = 10}) async {
    final db = await _database();
    final rows = await db.rawQuery(
      'SELECT label, COUNT(*) AS cnt FROM events '
      'WHERE type = ? AND ts >= ? AND ts < ? GROUP BY label '
      'ORDER BY cnt DESC LIMIT ?',
      ['tap', range.startMs, range.endMs, limit],
    );
    return rows
        .map((r) => LabelCount(r['label'] as String? ?? '', r['cnt'] as int))
        .toList();
  }

  Future<List<LabelCount>> categoryShares(StatsRange range) async {
    final db = await _database();
    final rows = await db.rawQuery(
      'SELECT category, COUNT(*) AS cnt FROM events '
      'WHERE type = ? AND ts >= ? AND ts < ? GROUP BY category '
      'ORDER BY cnt DESC',
      ['tap', range.startMs, range.endMs],
    );
    return rows
        .map((r) =>
            LabelCount(r['category'] as String? ?? '기타', r['cnt'] as int))
        .toList();
  }

  /// 기간의 날짜별 탭 횟수 (빈 날은 0으로 채움).
  Future<List<DailyCount>> dailyCounts(StatsRange range) async {
    final db = await _database();
    final rows = await db.rawQuery(
      'SELECT ts FROM events WHERE type = ? AND ts >= ? AND ts < ?',
      ['tap', range.startMs, range.endMs],
    );
    final firstDay =
        DateTime(range.start.year, range.start.month, range.start.day);
    final counts = <DateTime, int>{
      for (var i = 0; i < range.dayCount; i++)
        firstDay.add(Duration(days: i)): 0,
    };
    for (final row in rows) {
      final ts = DateTime.fromMillisecondsSinceEpoch(row['ts'] as int);
      final day = DateTime(ts.year, ts.month, ts.day);
      if (counts.containsKey(day)) {
        counts[day] = counts[day]! + 1;
      }
    }
    return counts.entries.map((e) => DailyCount(e.key, e.value)).toList();
  }

  /// 주별(월요일 시작) 평균 문장 길이. 기간 안 모든 주를 빈 주 포함해 돌려준다.
  Future<List<WeeklyAvg>> weeklySentenceLength(StatsRange range) async {
    final db = await _database();
    final rows = await db.rawQuery(
      'SELECT ts, word_count FROM events '
      'WHERE type = ? AND ts >= ? AND ts < ?',
      ['sentence', range.startMs, range.endMs],
    );

    DateTime weekStartOf(DateTime d) {
      final day = DateTime(d.year, d.month, d.day);
      return day.subtract(Duration(days: day.weekday - 1));
    }

    final totals = <DateTime, int>{};
    final counts = <DateTime, int>{};
    final firstWeek = weekStartOf(range.start);
    final lastWeek = weekStartOf(
        range.endExclusive.subtract(const Duration(milliseconds: 1)));
    for (var week = firstWeek;
        !week.isAfter(lastWeek);
        week = week.add(const Duration(days: 7))) {
      totals[week] = 0;
      counts[week] = 0;
    }
    for (final row in rows) {
      final ts = DateTime.fromMillisecondsSinceEpoch(row['ts'] as int);
      final week = weekStartOf(ts);
      final words = row['word_count'] as int? ?? 0;
      if (!totals.containsKey(week)) continue;
      totals[week] = totals[week]! + words;
      counts[week] = counts[week]! + 1;
    }
    return [
      for (final week in totals.keys)
        WeeklyAvg(
          week,
          counts[week] == 0 ? 0 : totals[week]! / counts[week]!,
          counts[week]!,
        ),
    ];
  }

  /// 기간 안에 한 번이라도 눌린 카드 id 집합.
  Future<Set<String>> usedCardIds(StatsRange range) async {
    final db = await _database();
    final rows = await db.rawQuery(
      'SELECT DISTINCT card_id FROM events '
      'WHERE type = ? AND ts >= ? AND ts < ?',
      ['tap', range.startMs, range.endMs],
    );
    return rows
        .map((r) => r['card_id'] as String?)
        .whereType<String>()
        .toSet();
  }

  /// [cardId] 다음에 자주 이어 누른 카드 id를 많이 누른 순으로 돌려준다.
  ///
  /// 우연한 한 번짜리 조합은 제안하지 않도록 [minCount]회 이상만 포함한다.
  Future<List<String>> suggestNext(
    String cardId, {
    int limit = 3,
    int minCount = 2,
  }) async {
    try {
      final bigrams = await _ensureBigrams();
      final next = bigrams[cardId];
      if (next == null) return const [];
      final entries = next.entries.where((e) => e.value >= minCount).toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      return [for (final e in entries.take(limit)) e.key];
    } catch (_) {
      return const []; // 제안 실패가 의사소통을 막으면 안 된다.
    }
  }

  Future<Map<String, Map<String, int>>> _ensureBigrams() async {
    if (_bigrams != null) return _bigrams!;
    final db = await _database();
    final cutoff = DateTime.now()
        .subtract(const Duration(days: bigramDays))
        .millisecondsSinceEpoch;
    final rows = await db.rawQuery(
      'SELECT ts, card_id FROM events '
      'WHERE type = ? AND ts >= ? ORDER BY ts',
      ['tap', cutoff],
    );
    final map = <String, Map<String, int>>{};
    String? prevId;
    int? prevTs;
    for (final row in rows) {
      final id = row['card_id'] as String?;
      final ts = row['ts'] as int;
      if (id != null &&
          prevId != null &&
          prevId != id &&
          ts - prevTs! <= bigramWindow.inMilliseconds) {
        final next = map.putIfAbsent(prevId, () => {});
        next[id] = (next[id] ?? 0) + 1;
      }
      if (id != null) {
        prevId = id;
        prevTs = ts;
      }
    }
    _bigrams = map;
    return map;
  }

  /// 전체 기록을 CSV 문자열로 내보낸다.
  Future<String> exportCsv() async {
    final db = await _database();
    final rows = await db.query('events', orderBy: 'ts');
    final buffer = StringBuffer('일시,종류,낱말,카테고리,문장길이\n');
    for (final row in rows) {
      final ts =
          DateTime.fromMillisecondsSinceEpoch(row['ts'] as int).toLocal();
      final type = row['type'] == 'tap' ? '카드' : '문장';
      String esc(Object? v) {
        final s = (v ?? '').toString();
        return s.contains(',') || s.contains('"')
            ? '"${s.replaceAll('"', '""')}"'
            : s;
      }

      buffer.writeln([
        ts.toIso8601String(),
        type,
        esc(row['label']),
        esc(row['category']),
        row['word_count'] ?? '',
      ].join(','));
    }
    return buffer.toString();
  }

  Future<void> reset() async {
    final db = await _database();
    await db.delete('events');
    _bigrams = null;
    _bigramLastCardId = null;
    _bigramLastTs = null;
  }
}
