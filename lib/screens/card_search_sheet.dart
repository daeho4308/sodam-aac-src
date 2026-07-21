import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import 'card_edit_sheet.dart';

/// 검색 결과 한 건: 카드와 소속 (categoryId가 null이면 핵심낱말).
typedef _SearchHit = ({CardItem card, String? categoryId, String categoryName});

/// 편집 모드에서 카드를 이름으로 찾아 바로 수정 시트를 여는 검색 시트.
Future<void> showCardSearchSheet(BuildContext context) async {
  final app = context.read<AppState>();
  final hit = await showModalBottomSheet<_SearchHit>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => ChangeNotifierProvider.value(
      value: app,
      child: const _CardSearchSheet(),
    ),
  );
  if (hit == null || !context.mounted) return;
  // 수정 후 돌아왔을 때 그 카드가 보이도록 카테고리를 먼저 선택해 둔다.
  if (hit.categoryId != null) app.selectCategory(hit.categoryId!);
  await showCardEditSheet(context,
      existing: hit.card, categoryId: hit.categoryId);
}

class _CardSearchSheet extends StatefulWidget {
  const _CardSearchSheet();

  @override
  State<_CardSearchSheet> createState() => _CardSearchSheetState();
}

class _CardSearchSheetState extends State<_CardSearchSheet> {
  String _query = '';

  List<_SearchHit> _search(AppState app) {
    final q = _query.trim();
    bool matches(CardItem c) =>
        q.isEmpty ||
        c.label.contains(q) ||
        (c.speakText?.contains(q) ?? false);

    return [
      for (final c in app.board.coreCards)
        if (matches(c)) (card: c, categoryId: null, categoryName: '핵심낱말'),
      for (final cat in app.board.categories)
        for (final c in cat.cards)
          if (matches(c))
            (card: c, categoryId: cat.id, categoryName: cat.name),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final hits = _search(app);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final height = MediaQuery.of(context).size.height * 0.85;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SizedBox(
        height: height,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: TextField(
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: '카드 찾기',
                  hintText: '낱말이나 말할 문구로 검색',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                _query.trim().isEmpty
                    ? '전체 카드 ${hits.length}개'
                    : '검색 결과 ${hits.length}개',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
              ),
            ),
            Expanded(
              child: hits.isEmpty
                  ? Center(
                      child: Text(
                        '찾는 카드가 없어요',
                        style: TextStyle(
                            color: Colors.grey.shade500, fontSize: 16),
                      ),
                    )
                  : ListView.builder(
                      itemCount: hits.length,
                      itemBuilder: (context, index) {
                        final hit = hits[index];
                        final card = hit.card;
                        final speak = card.speakText?.trim();
                        return ListTile(
                          leading: _CardThumb(card: card),
                          title: Row(
                            children: [
                              Flexible(
                                child: Text(card.label,
                                    overflow: TextOverflow.ellipsis),
                              ),
                              if (card.hidden)
                                const Padding(
                                  padding: EdgeInsets.only(left: 6),
                                  child: Icon(Icons.visibility_off,
                                      size: 16, color: Colors.black45),
                                ),
                              if (card.blocked)
                                Padding(
                                  padding: const EdgeInsets.only(left: 6),
                                  child: Icon(Icons.block,
                                      size: 16, color: Colors.red.shade600),
                                ),
                              if (card.audioFile != null)
                                const Padding(
                                  padding: EdgeInsets.only(left: 6),
                                  child: Icon(Icons.mic,
                                      size: 16, color: Colors.black45),
                                ),
                            ],
                          ),
                          subtitle: Text(
                            speak != null && speak.isNotEmpty
                                ? '${hit.categoryName} · "$speak"'
                                : hit.categoryName,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing:
                              const Icon(Icons.edit, color: Colors.black38),
                          onTap: () => Navigator.of(context).pop(hit),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 목록용 작은 카드 미리보기: 사진 > 이모지 > 낱말 첫 글자.
class _CardThumb extends StatelessWidget {
  const _CardThumb({required this.card});

  final CardItem card;

  @override
  Widget build(BuildContext context) {
    Widget inner;
    if (card.imageFile != null) {
      inner = FutureBuilder(
        future: context.read<AppState>().imageFile(card.imageFile!),
        builder: (context, snapshot) {
          final file = snapshot.data;
          if (file == null || !file.existsSync()) return _fallback();
          return Image.file(file, fit: BoxFit.cover);
        },
      );
    } else {
      inner = _fallback();
    }
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: Color(card.colorValue),
        borderRadius: BorderRadius.circular(8),
      ),
      clipBehavior: Clip.antiAlias,
      child: inner,
    );
  }

  Widget _fallback() {
    final text = (card.emoji != null && card.emoji!.isNotEmpty)
        ? card.emoji!
        : (card.label.isNotEmpty ? card.label.characters.first : '');
    return Center(
      child: Text(text, style: const TextStyle(fontSize: 22)),
    );
  }
}
