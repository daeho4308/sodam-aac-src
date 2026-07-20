import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/models.dart';
import '../services/stats_service.dart';
import '../state/app_state.dart';

/// 사용 빈도 통계 화면 (보호자용). 모든 데이터는 기기 안에만 있다.
class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsData {
  const _StatsData({
    required this.summary,
    required this.topWords,
    required this.categoryShares,
    required this.daily,
    required this.weekly,
    required this.unused,
    required this.promotable,
  });

  final StatsSummary summary;
  final List<LabelCount> topWords;
  final List<LabelCount> categoryShares;
  final List<DailyCount> daily;
  final List<WeeklyAvg> weekly;

  /// 기간 안에 한 번도 안 누른 카드 (이미 숨긴 카드는 제외).
  final List<({CardItem card, String categoryName})> unused;

  /// 자주 쓴 낱말 중 핵심낱말로 올릴 수 있는 카드 (낱말 → 원본 카드).
  final Map<String, CardItem> promotable;
}

class _StatsScreenState extends State<StatsScreen> {
  /// 프리셋 일수. null이면 직접 설정한 기간 사용.
  int? _presetDays = 7;
  DateTimeRange? _customRange;
  Future<_StatsData>? _future;

  static const _customValue = -1;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  StatsRange get _range {
    if (_presetDays != null) return StatsRange.lastDays(_presetDays!);
    final custom = _customRange!;
    return StatsRange.days(custom.start, custom.end);
  }

  void _reload() {
    final app = context.read<AppState>();
    _future = _load(app);
    setState(() {});
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: now.subtract(
          const Duration(days: StatsService.retentionDays)),
      lastDate: now,
      initialDateRange: _customRange ??
          DateTimeRange(
              start: now.subtract(const Duration(days: 6)), end: now),
      helpText: '통계 기간 선택',
      saveText: '확인',
    );
    if (picked == null) return;
    _customRange = picked;
    _presetDays = null;
    _reload();
  }

  Future<_StatsData> _load(AppState app) async {
    final stats = app.stats;
    final range = _range;
    final summary = await stats.summary(range);
    final topWords = await stats.topWords(range);
    final categoryShares = await stats.categoryShares(range);
    final daily = await stats.dailyCounts(range);
    final weekly = await stats.weeklySentenceLength(range);
    final usedIds = await stats.usedCardIds(range);

    final unused = <({CardItem card, String categoryName})>[];
    for (final card in app.board.coreCards) {
      if (!usedIds.contains(card.id) && !card.hidden) {
        unused.add((card: card, categoryName: '핵심낱말'));
      }
    }
    for (final category in app.board.categories) {
      for (final card in category.cards) {
        if (!usedIds.contains(card.id) && !card.hidden) {
          unused.add((card: card, categoryName: category.name));
        }
      }
    }

    // 자주 쓴 낱말 중 아직 핵심낱말에 없는 카드는 올리기 제안 대상.
    final coreLabels = app.board.coreCards.map((c) => c.label).toSet();
    final promotable = <String, CardItem>{};
    for (final word in topWords) {
      if (coreLabels.contains(word.label)) continue;
      for (final category in app.board.categories) {
        for (final card in category.cards) {
          if (card.label == word.label && !card.hidden) {
            promotable[word.label] = card;
            break;
          }
        }
        if (promotable.containsKey(word.label)) break;
      }
    }

    return _StatsData(
      summary: summary,
      topWords: topWords,
      categoryShares: categoryShares,
      daily: daily,
      weekly: weekly,
      unused: unused,
      promotable: promotable,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('사용 통계')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 7, label: Text('7일')),
                ButtonSegment(value: 30, label: Text('30일')),
                ButtonSegment(value: 365, label: Text('1년')),
                ButtonSegment(
                    value: _customValue,
                    label: Text('직접 설정'),
                    icon: Icon(Icons.calendar_month, size: 16)),
              ],
              selected: {_presetDays ?? _customValue},
              onSelectionChanged: (selection) {
                final value = selection.first;
                if (value == _customValue) {
                  // 이미 직접 설정 상태에서 다시 누르면 달력을 다시 연다.
                  _pickCustomRange();
                } else {
                  _presetDays = value;
                  _reload();
                }
              },
            ),
          ),
          if (_presetDays == null && _customRange != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: InkWell(
                onTap: _pickCustomRange,
                child: Text(
                  '${_formatDate(_customRange!.start)} ~ '
                  '${_formatDate(_customRange!.end)} (바꾸려면 누르세요)',
                  style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          Expanded(
            child: FutureBuilder<_StatsData>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                      child: Text('통계를 불러오지 못했습니다: ${snapshot.error}'));
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                return _buildBody(context, snapshot.data!);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context, _StatsData data) {
    final app = context.read<AppState>();
    final theme = Theme.of(context);
    final barColor = theme.colorScheme.primary;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        // 요약
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _SummaryItem(
                    label: '카드 누름', value: '${data.summary.tapCount}회'),
                _SummaryItem(
                    label: '문장 재생', value: '${data.summary.sentenceCount}회'),
                _SummaryItem(
                  label: '평균 문장 길이',
                  value: data.summary.sentenceCount == 0
                      ? '-'
                      : '${data.summary.avgSentenceLength.toStringAsFixed(1)}낱말',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        if (data.summary.tapCount == 0)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: Text(
                '아직 기록이 없어요.\n소통판에서 카드를 누르면 자동으로 기록됩니다.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade600),
              ),
            ),
          )
        else ...[
          _SectionTitle('자주 쓴 낱말'),
          for (final word in data.topWords)
            _BarRow(
              label: word.label,
              count: word.count,
              maxCount: data.topWords.first.count,
              color: barColor,
              // 올리기 버튼이 없는 줄에도 같은 폭을 차지시켜 막대를 정렬한다.
              trailing: data.promotable[word.label] != null
                  ? Tooltip(
                      message: '핵심낱말로 올리기 — 자주 쓰니 왼쪽 고정 열에도 두면 좋아요',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () =>
                            _promote(data.promotable[word.label]!),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(Icons.push_pin_outlined,
                              size: 18, color: barColor),
                        ),
                      ),
                    )
                  : (data.promotable.isNotEmpty
                      ? const SizedBox(width: 26)
                      : null),
            ),
          if (data.promotable.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '📌 를 누르면 그 카드를 핵심낱말 열에도 추가해요.',
                style:
                    TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
            ),
          const SizedBox(height: 16),

          _SectionTitle('카테고리별 사용'),
          for (final share in data.categoryShares)
            _BarRow(
              label: share.label,
              count: share.count,
              maxCount: data.categoryShares.first.count,
              color: _categoryColor(app.board, share.label, barColor),
              suffix:
                  '${(share.count * 100 / data.summary.tapCount).round()}%',
            ),
          const SizedBox(height: 16),

          _SectionTitle(data.daily.length > 31 ? '일별 사용량 (마지막 31일)' : '일별 사용량'),
          _DailyChart(
            daily: data.daily.length > 31
                ? data.daily.sublist(data.daily.length - 31)
                : data.daily,
            color: barColor,
          ),
          const SizedBox(height: 16),

          // 언어 발달 추이: 2주 이상 데이터가 있을 때만 의미가 있다.
          if (data.weekly.length >= 2 &&
              data.weekly.any((w) => w.count > 0)) ...[
            _SectionTitle('주별 평균 문장 길이'),
            _WeeklyChart(weekly: data.weekly, color: barColor),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '문장 길이(낱말 수)가 늘어나는 것은 언어 발달의 좋은 신호예요.',
                style:
                    TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ],

        // 안 쓴 카드: 눈 아이콘을 누르면 소통판에서 숨긴다.
        if (data.unused.isNotEmpty)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text(
              '이 기간에 안 쓴 카드 ${data.unused.length}장',
              style: const TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w600),
            ),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final entry in data.unused)
                        Chip(
                          label: Text(entry.card.label),
                          visualDensity: VisualDensity.compact,
                          deleteIcon: const Icon(Icons.visibility_off,
                              size: 18),
                          deleteButtonTooltipMessage:
                              '숨기기 (${entry.categoryName})',
                          onDeleted: () => _hideCard(entry.card),
                        ),
                    ],
                  ),
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    '숨긴 카드는 소통판에서 안 보여요. 편집 모드에서 다시 켤 수 있어요.',
                    style: TextStyle(
                        fontSize: 12, color: Colors.grey.shade600),
                  ),
                ),
              ),
            ],
          ),
        const Divider(),
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: _exportCsv,
              icon: const Icon(Icons.table_view),
              label: const Text('CSV 내보내기'),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: _resetStats,
              icon: const Icon(Icons.delete_outline),
              label: const Text('통계 초기화'),
              style: TextButton.styleFrom(
                  foregroundColor: Colors.red.shade600),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          '통계는 이 기기에만 저장되고 1년이 지난 기록은 자동으로 지워져요.',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
      ],
    );
  }

  String _formatDate(DateTime date) =>
      '${date.year}.${date.month}.${date.day}';

  Color _categoryColor(BoardData board, String name, Color fallback) {
    if (name == '핵심낱말') return const Color(AacPalette.social);
    for (final category in board.categories) {
      if (category.name == name) return Color(category.colorValue);
    }
    return fallback;
  }

  Future<void> _hideCard(CardItem card) async {
    final app = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await app.setCardHidden(cardId: card.id, hidden: true);
    if (!ok) return;
    _reload();
    messenger.showSnackBar(
      SnackBar(
        content: Text('"${card.label}" 카드를 숨겼어요.'),
        action: SnackBarAction(
          label: '되돌리기',
          onPressed: () async {
            await app.setCardHidden(cardId: card.id, hidden: false);
            _reload();
          },
        ),
      ),
    );
  }

  Future<void> _promote(CardItem card) async {
    final app = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    await app.promoteToCore(card);
    _reload();
    messenger.showSnackBar(
      SnackBar(
        content: Text('"${card.label}" 카드를 핵심낱말 열에 추가했어요.'),
      ),
    );
  }

  Future<void> _exportCsv() async {
    final app = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      final csv = await app.stats.exportCsv();
      // 엑셀에서 한글이 깨지지 않도록 BOM을 붙인다.
      final bytes = utf8.encode('﻿$csv');
      final now = DateTime.now();
      final fileName = 'aac_stats_${now.year}'
          '${now.month.toString().padLeft(2, '0')}'
          '${now.day.toString().padLeft(2, '0')}.csv';

      if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
        final savePath = await FilePicker.platform.saveFile(
          dialogTitle: '통계 저장',
          fileName: fileName,
          type: FileType.custom,
          allowedExtensions: ['csv'],
        );
        if (savePath == null) return;
        await File(savePath).writeAsBytes(bytes);
        messenger.showSnackBar(
            const SnackBar(content: Text('CSV 파일을 저장했습니다.')));
      } else {
        final tempDir = await getTemporaryDirectory();
        final file =
            File('${tempDir.path}${Platform.pathSeparator}$fileName');
        await file.writeAsBytes(bytes);
        await Share.shareXFiles(
          [XFile(file.path, mimeType: 'text/csv')],
          subject: 'AAC 사용 통계',
        );
      }
    } catch (e) {
      messenger.showSnackBar(
          SnackBar(content: Text('CSV 내보내기에 실패했습니다: $e')));
    }
  }

  Future<void> _resetStats() async {
    final app = context.read<AppState>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('통계 초기화'),
        content: const Text('기록된 사용 통계를 모두 지울까요?\n되돌릴 수 없습니다.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('지우기'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await app.stats.reset();
    _reload();
  }
}

class _SummaryItem extends StatelessWidget {
  const _SummaryItem({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      child: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}

/// 가로 막대 한 줄: 라벨 · 막대 · 값.
class _BarRow extends StatelessWidget {
  const _BarRow({
    required this.label,
    required this.count,
    required this.maxCount,
    required this.color,
    this.suffix,
    this.trailing,
  });

  final String label;
  final int count;
  final int maxCount;
  final Color color;
  final String? suffix;

  /// 줄 끝에 붙는 동작 버튼 (예: 핵심낱말로 올리기).
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final fraction = maxCount == 0 ? 0.0 : count / maxCount;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 90,
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14),
            ),
          ),
          Expanded(
            child: Container(
              height: 14,
              decoration: BoxDecoration(
                color: Colors.grey.shade200,
                borderRadius: BorderRadius.circular(4),
              ),
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: fraction.clamp(0.02, 1.0),
                child: Container(
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            width: 64,
            child: Text(
              suffix == null ? '$count' : '$count ($suffix)',
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 13),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// 주별 평균 문장 길이 막대 차트.
class _WeeklyChart extends StatelessWidget {
  const _WeeklyChart({required this.weekly, required this.color});

  final List<WeeklyAvg> weekly;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final maxAvg = weekly.fold<double>(
        0, (max, w) => w.average > max ? w.average : max);
    final labelStep = (weekly.length / 8).ceil().clamp(1, 52);

    return SizedBox(
      height: 120,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < weekly.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (weekly[i].count > 0)
                      Text(
                        weekly[i].average.toStringAsFixed(1),
                        style: TextStyle(
                            fontSize: 9, color: Colors.grey.shade600),
                      ),
                    const SizedBox(height: 2),
                    Container(
                      height: maxAvg == 0
                          ? 2
                          : 2 + 78 * weekly[i].average / maxAvg,
                      decoration: BoxDecoration(
                        color: weekly[i].count == 0
                            ? Colors.grey.shade300
                            : color,
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(3)),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      i % labelStep == 0
                          ? '${weekly[i].weekStart.month}/'
                              '${weekly[i].weekStart.day}'
                          : '',
                      style: TextStyle(
                          fontSize: 9, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 최근 며칠간의 세로 막대 미니 차트.
class _DailyChart extends StatelessWidget {
  const _DailyChart({required this.daily, required this.color});

  final List<DailyCount> daily;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final maxCount =
        daily.fold<int>(0, (max, d) => d.count > max ? d.count : max);
    // 막대가 많으면 숫자/날짜 라벨을 솎아낸다.
    final showValues = daily.length <= 16;
    final labelStep = (daily.length / 10).ceil().clamp(1, 31);

    return SizedBox(
      height: 120,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < daily.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1.5),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (showValues && daily[i].count > 0)
                      Text(
                        '${daily[i].count}',
                        style: TextStyle(
                            fontSize: 9, color: Colors.grey.shade600),
                      ),
                    const SizedBox(height: 2),
                    Container(
                      height: maxCount == 0
                          ? 2
                          : 2 + 80 * daily[i].count / maxCount,
                      decoration: BoxDecoration(
                        color: daily[i].count == 0
                            ? Colors.grey.shade300
                            : color,
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(3)),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      i % labelStep == 0 ? '${daily[i].day.day}' : '',
                      style: TextStyle(
                          fontSize: 9, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
