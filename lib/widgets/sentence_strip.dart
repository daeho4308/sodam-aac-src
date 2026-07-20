import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../screens/saved_sentences_sheet.dart';
import '../state/app_state.dart';
import 'card_tile.dart';

/// 화면 상단 문장 스트립: 누른 카드가 순서대로 쌓이고, 재생 버튼으로
/// 문장 전체를 말한다.
///
/// - ⭐: 자주 쓰는 문장 열기/저장
/// - 스트립 카드: 탭하면 그 낱말만 말하기, ✕로 삭제, 길게 눌러 끌면 순서 변경
class SentenceStrip extends StatelessWidget {
  const SentenceStrip({super.key, this.narrow = false, this.onOpenSettings});

  /// 좁은 화면(폰 세로 모드)에서는 버튼들을 2×2로 작게 배치한다.
  final bool narrow;

  /// 좁은 화면에서 스트립 안에 함께 표시되는 설정 버튼의 동작.
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();

    return Container(
      height: 96,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: Colors.grey.shade300, width: 2),
        ),
      ),
      child: Row(
        children: [
          // 자주 쓰는 문장
          Tooltip(
            message: '자주 쓰는 문장',
            child: Material(
              color: Colors.amber.shade100,
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                onTap: () => showSavedSentencesSheet(context),
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 40,
                  height: double.infinity,
                  child: Icon(Icons.star,
                      color: Colors.amber.shade800, size: 24),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: app.sentence.isEmpty
                ? Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '카드를 눌러 문장을 만들어요',
                      style: TextStyle(
                        color: Colors.grey.shade400,
                        fontSize: 16,
                      ),
                    ),
                  )
                : ReorderableListView.builder(
                    scrollDirection: Axis.horizontal,
                    onReorder: app.reorderSentence,
                    proxyDecorator: (child, index, animation) =>
                        Material(color: Colors.transparent, child: child),
                    itemCount: app.sentence.length,
                    itemBuilder: (context, index) {
                      final entry = app.sentence[index];
                      return Padding(
                        key: ValueKey(entry.uid),
                        padding: const EdgeInsets.only(right: 6),
                        child: SizedBox(
                          width: 68,
                          child: Stack(
                            children: [
                              CardTile(
                                card: entry.card,
                                compact: true,
                                onTap: () => app.speakCard(entry.card),
                              ),
                              Positioned(
                                top: 0,
                                right: 0,
                                child: GestureDetector(
                                  onTap: () =>
                                      app.removeSentenceEntry(entry.uid),
                                  child: Container(
                                    width: 18,
                                    height: 18,
                                    decoration: BoxDecoration(
                                      color: Colors.black45,
                                      borderRadius:
                                          BorderRadius.circular(9),
                                    ),
                                    child: const Icon(Icons.close,
                                        size: 12, color: Colors.white),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          const SizedBox(width: 8),
          if (narrow)
            _CompactButtons(app: app, onOpenSettings: onOpenSettings)
          else ...[
            _StripButton(
              icon: Icons.volume_up,
              color: Colors.green.shade600,
              tooltip: '문장 말하기',
              onTap: app.speakSentence,
            ),
            const SizedBox(width: 6),
            _StripButton(
              icon: Icons.backspace_outlined,
              color: Colors.orange.shade700,
              tooltip: '한 개 지우기',
              onTap: app.backspaceSentence,
            ),
            const SizedBox(width: 6),
            _StripButton(
              icon: Icons.delete_outline,
              color: Colors.red.shade400,
              tooltip: '모두 지우기',
              onTap: app.clearSentence,
            ),
          ],
        ],
      ),
    );
  }
}

class _StripButton extends StatelessWidget {
  const _StripButton({
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 64,
            height: double.infinity,
            child: Icon(icon, color: Colors.white, size: 32),
          ),
        ),
      ),
    );
  }
}

/// 좁은 화면용 2×2 소형 버튼 묶음: 한 개 지우기·말하기 / 모두 지우기·설정.
class _CompactButtons extends StatelessWidget {
  const _CompactButtons({required this.app, this.onOpenSettings});

  final AppState app;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    Widget button({
      required IconData icon,
      required Color color,
      required String tooltip,
      required VoidCallback onTap,
    }) {
      return Expanded(
        child: Tooltip(
          message: tooltip,
          child: Material(
            color: color,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(8),
              child: Icon(icon, color: Colors.white, size: 20),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      width: 92,
      child: Column(
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                button(
                  icon: Icons.backspace_outlined,
                  color: Colors.orange.shade700,
                  tooltip: '한 개 지우기',
                  onTap: app.backspaceSentence,
                ),
                const SizedBox(width: 4),
                button(
                  icon: Icons.volume_up,
                  color: Colors.green.shade600,
                  tooltip: '문장 말하기',
                  onTap: app.speakSentence,
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                button(
                  icon: Icons.delete_outline,
                  color: Colors.red.shade400,
                  tooltip: '모두 지우기',
                  onTap: app.clearSentence,
                ),
                const SizedBox(width: 4),
                button(
                  icon: Icons.settings,
                  color: Colors.blueGrey.shade300,
                  tooltip: '보호자 설정',
                  onTap: onOpenSettings ?? () {},
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
