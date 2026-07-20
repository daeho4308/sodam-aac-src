import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../widgets/card_tile.dart';

/// 자주 쓰는 문장 시트: 저장된 문장을 눌러 바로 말하고,
/// 현재 문장 스트립을 저장할 수 있다.
Future<void> showSavedSentencesSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    useSafeArea: true,
    builder: (_) => ChangeNotifierProvider.value(
      value: context.read<AppState>(),
      child: const _SavedSentencesSheet(),
    ),
  );
}

class _SavedSentencesSheet extends StatelessWidget {
  const _SavedSentencesSheet();

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final saved = app.board.savedSentences;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.star, color: Colors.amber.shade800),
              const SizedBox(width: 8),
              Text(
                '자주 쓰는 문장',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const Spacer(),
              if (app.sentence.isNotEmpty)
                FilledButton.icon(
                  onPressed: () async {
                    await app.saveCurrentSentence();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('문장을 저장했어요.')),
                      );
                    }
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('현재 문장 저장'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (saved.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                app.sentence.isEmpty
                    ? '아직 저장된 문장이 없어요.\n'
                        '카드로 문장을 만든 뒤 여기서 저장할 수 있어요.'
                    : '아직 저장된 문장이 없어요.\n'
                        '위의 "현재 문장 저장"을 눌러 보세요.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade600),
              ),
            )
          else
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: saved.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final sentence = saved[index];
                  return ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 4),
                    leading: Icon(Icons.volume_up,
                        color: Colors.green.shade600),
                    // 글을 못 읽는 아이도 고를 수 있게 카드 그림으로 보여준다.
                    title: SizedBox(
                      height: 76,
                      child: IgnorePointer(
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: sentence.cards.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(width: 5),
                          itemBuilder: (context, cardIndex) => SizedBox(
                            width: 60,
                            child: CardTile(
                              card: sentence.cards[cardIndex],
                              compact: true,
                              onTap: () {},
                            ),
                          ),
                        ),
                      ),
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        sentence.label,
                        style: TextStyle(
                            fontSize: 13, color: Colors.grey.shade600),
                      ),
                    ),
                    onTap: () => app.speakSavedSentence(sentence),
                    trailing: IconButton(
                      tooltip: '삭제',
                      icon: Icon(Icons.delete_outline,
                          color: Colors.red.shade400),
                      onPressed: () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: const Text('문장 삭제'),
                            content:
                                Text('"${sentence.label}"\n문장을 삭제할까요?'),
                            actions: [
                              TextButton(
                                onPressed: () =>
                                    Navigator.pop(context, false),
                                child: const Text('취소'),
                              ),
                              FilledButton(
                                onPressed: () =>
                                    Navigator.pop(context, true),
                                child: const Text('삭제'),
                              ),
                            ],
                          ),
                        );
                        if (confirmed == true) {
                          await app.deleteSavedSentence(sentence.id);
                        }
                      },
                    ),
                  );
                },
              ),
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
