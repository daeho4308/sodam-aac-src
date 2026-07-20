import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../widgets/card_tile.dart';
import '../widgets/parent_gate.dart';
import '../widgets/sentence_strip.dart';
import 'card_edit_sheet.dart';
import 'card_search_sheet.dart';
import 'category_edit_sheet.dart';
import 'settings_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    // 좁은 화면(폰 세로 모드) 여부. 상단 버튼 배치와 열 폭에 함께 쓴다.
    final narrow = MediaQuery.of(context).size.width < 600;

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 96,
              child: narrow
                  // 좁은 화면: 설정 버튼까지 스트립 안 2×2 그리드로 통합.
                  ? SentenceStrip(
                      narrow: true,
                      onOpenSettings: () => _openSettings(context),
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Expanded(child: SentenceStrip()),
                        Container(
                          color: Colors.white,
                          padding: const EdgeInsets.only(right: 4),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                tooltip: '보호자 설정',
                                icon: Icon(Icons.settings,
                                    color: Colors.grey.shade500),
                                onPressed: () => _openSettings(context),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
            if (app.editMode) _EditModeBanner(app: app),
            if (!app.editMode &&
                app.settings.wordSuggestions &&
                app.suggestions.isNotEmpty)
              _SuggestionRow(narrow: narrow),
            // 좁은 화면에서도 태블릿과 같은 세로 열 구조를 유지하되,
            // 열 폭을 줄이고 격자 열 수를 자동으로 계산한다. 카드 위치가
            // 화면 방향에 따라 바뀌지 않아 아이의 운동 기억에 유리하다.
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (app.settings.showCoreColumn)
                    _CoreColumn(narrow: narrow),
                  _CategoryRail(narrow: narrow),
                  Expanded(child: _CardGrid(narrow: narrow)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openSettings(BuildContext context) async {
    final app = context.read<AppState>();
    // 편집 모드 중에는 게이트 없이 바로 (이미 보호자가 열어 둔 상태).
    if (!app.editMode) {
      final passed = await showParentGate(context);
      if (!passed || !context.mounted) return;
    }
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );
  }
}

class _EditModeBanner extends StatelessWidget {
  const _EditModeBanner({required this.app});

  final AppState app;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.amber.shade200,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          const Icon(Icons.edit, size: 18),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              '편집 모드 — 누르면 수정, ＋로 추가, 길게 눌러 끌면 순서 변경',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          IconButton(
            tooltip: '카드 찾기',
            icon: const Icon(Icons.search, size: 20),
            onPressed: () => showCardSearchSheet(context),
          ),
          TextButton(
            onPressed: () => app.setEditMode(false),
            child: const Text('완료'),
          ),
        ],
      ),
    );
  }
}

/// 마지막 누른 카드 다음에 자주 이어 누른 카드 제안 줄.
class _SuggestionRow extends StatelessWidget {
  const _SuggestionRow({this.narrow = false});

  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();

    return Container(
      height: narrow ? 64 : 76,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        border: Border(
          bottom: BorderSide(color: Colors.grey.shade300),
        ),
      ),
      child: Row(
        children: [
          Tooltip(
            message: '다음 낱말 제안 — 이어서 자주 누른 카드예요',
            child: Icon(Icons.tips_and_updates_outlined,
                size: 20, color: Colors.amber.shade800),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final suggestion in app.suggestions)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: SizedBox(
                      width: narrow ? 60 : 72,
                      child: CardTile(
                        card: suggestion.card,
                        compact: true,
                        onTap: () => app.tapCard(suggestion.card,
                            categoryName: suggestion.categoryName),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 왼쪽 핵심낱말 고정 열.
class _CoreColumn extends StatelessWidget {
  const _CoreColumn({this.narrow = false});

  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    // 숨긴 카드는 편집 모드에서만 보인다.
    final cards = app.editMode
        ? app.board.coreCards
        : app.board.coreCards.where((c) => !c.hidden).toList();

    return Container(
      width: narrow ? 82 : 108,
      color: Colors.white,
      padding: const EdgeInsets.all(6),
      child: Column(
        children: [
          Expanded(
            child: ListView.separated(
              itemCount: cards.length,
              separatorBuilder: (_, _) => const SizedBox(height: 6),
              itemBuilder: (context, index) {
                final card = cards[index];
                final tile = CardTile(
                  card: card,
                  compact: narrow,
                  showEditBadge: app.editMode,
                  onTap: () => app.editMode
                      ? showCardEditSheet(context,
                          existing: card, categoryId: null)
                      : app.tapCard(card),
                );
                return SizedBox(
                  height: narrow ? 72 : 88,
                  child: app.editMode
                      ? _DraggableCard(
                          card: card,
                          categoryId: null,
                          feedbackSize: narrow ? 70 : 88,
                          child: tile,
                        )
                      : tile,
                );
              },
            ),
          ),
          if (app.editMode)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () =>
                      showCardEditSheet(context, categoryId: null),
                  child: const Icon(Icons.add),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 카테고리 세로 레일.
class _CategoryRail extends StatelessWidget {
  const _CategoryRail({this.narrow = false});

  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final selected = app.selectedCategory;

    return Container(
      width: narrow ? 90 : 120,
      color: Colors.grey.shade200,
      padding: const EdgeInsets.all(6),
      child: Column(
        children: [
          Expanded(
            child: ListView.separated(
              itemCount: app.board.categories.length,
              separatorBuilder: (_, _) => const SizedBox(height: 6),
              itemBuilder: (context, index) {
                final category = app.board.categories[index];
                final isSelected = category.id == selected?.id;
                return Material(
                  color: isSelected
                      ? Color(category.colorValue)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => app.selectCategory(category.id),
                    onLongPress: app.editMode
                        ? () => showCategoryEditSheet(context,
                            existing: category)
                        : null,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? Colors.black38
                              : Colors.grey.shade300,
                          width: isSelected ? 2 : 1,
                        ),
                      ),
                      padding: EdgeInsets.symmetric(
                          horizontal: 4, vertical: narrow ? 8 : 10),
                      child: Column(
                        children: [
                          SizedBox(
                            width: narrow ? 30 : 40,
                            height: narrow ? 30 : 40,
                            child: _CategoryVisual(category: category),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            category.name,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: narrow ? 12 : 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (app.editMode)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Material(
                                color: Colors.black.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(12),
                                child: InkWell(
                                  onTap: () => showCategoryEditSheet(
                                      context,
                                      existing: category),
                                  borderRadius: BorderRadius.circular(12),
                                  child: const Padding(
                                    padding: EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 5),
                                    child: Icon(Icons.edit,
                                        size: 16, color: Colors.black54),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (app.editMode)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => showCategoryEditSheet(context),
                  child: const Icon(Icons.add),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 카테고리 아이콘: 이미지가 있으면 이미지, 없으면 이모지.
class _CategoryVisual extends StatelessWidget {
  const _CategoryVisual({required this.category});

  final Category category;

  @override
  Widget build(BuildContext context) {
    final emoji = FittedBox(
      fit: BoxFit.contain,
      child: Text(
        category.emoji ?? '📁',
        style: const TextStyle(fontSize: 28),
      ),
    );
    if (category.imageFile == null) return emoji;
    return FutureBuilder(
      future: context.read<AppState>().imageFile(category.imageFile!),
      builder: (context, snapshot) {
        final file = snapshot.data;
        if (file == null || !file.existsSync()) return emoji;
        return ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Image.file(file, fit: BoxFit.cover),
        );
      },
    );
  }
}

/// 선택된 카테고리의 카드 격자.
class _CardGrid extends StatelessWidget {
  const _CardGrid({this.narrow = false});

  /// 좁은 화면에서는 열 수 대신 카드 최대 폭 기준으로 자동 배치한다.
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final category = app.selectedCategory;

    if (category == null) {
      return Center(
        child: Text(
          app.editMode
              ? '왼쪽 아래 ＋ 버튼으로 카테고리를 만들어 주세요'
              : '카테고리가 없습니다',
          style: TextStyle(color: Colors.grey.shade500, fontSize: 16),
        ),
      );
    }

    // 숨긴 카드는 편집 모드에서만 보인다.
    final cards = app.editMode
        ? category.cards
        : category.cards.where((c) => !c.hidden).toList();
    final itemCount = cards.length + (app.editMode ? 1 : 0);

    return GridView.builder(
      padding: const EdgeInsets.all(10),
      gridDelegate: narrow
          ? const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 120,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.95,
            )
          : SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: app.settings.gridColumns,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.95,
            ),
      itemCount: itemCount,
      itemBuilder: (context, index) {
        if (index >= cards.length) {
          // 편집 모드의 카드 추가 타일
          return Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () =>
                  showCardEditSheet(context, categoryId: category.id),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                      color: Colors.grey.shade400,
                      width: 2,
                      style: BorderStyle.solid),
                ),
                child: Icon(Icons.add,
                    size: 48, color: Colors.grey.shade500),
              ),
            ),
          );
        }
        final card = cards[index];
        final tile = CardTile(
          card: card,
          showEditBadge: app.editMode,
          onTap: () => app.editMode
              ? showCardEditSheet(context,
                  existing: card, categoryId: category.id)
              : app.tapCard(card, categoryName: category.name),
        );
        if (!app.editMode) return tile;
        return _DraggableCard(
          card: card,
          categoryId: category.id,
          feedbackSize: narrow ? 100 : 130,
          child: tile,
        );
      },
    );
  }
}

/// 편집 모드에서 길게 눌러 끌면 같은 목록 안에서 순서를 바꾸는 래퍼.
///
/// 드래그 중에는 원래 자리가 흐려지고, 놓을 위치의 카드에 파란 테두리가
/// 표시된다. 놓으면 끌던 카드가 그 위치로 이동한다.
class _DraggableCard extends StatelessWidget {
  const _DraggableCard({
    required this.card,
    required this.categoryId,
    required this.feedbackSize,
    required this.child,
  });

  final CardItem card;

  /// null이면 핵심낱말 목록.
  final String? categoryId;
  final double feedbackSize;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();

    return DragTarget<String>(
      onWillAcceptWithDetails: (details) => details.data != card.id,
      onAcceptWithDetails: (details) => app.reorderCard(
        categoryId: categoryId,
        movedCardId: details.data,
        targetCardId: card.id,
      ),
      builder: (context, candidates, rejected) {
        final content = candidates.isNotEmpty
            ? Container(
                foregroundDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.blue.shade400, width: 3),
                ),
                child: child,
              )
            : child;
        return LongPressDraggable<String>(
          data: card.id,
          feedback: SizedBox(
            width: feedbackSize,
            height: feedbackSize,
            // 오버레이에는 Provider가 없으므로 명시적으로 넘겨준다.
            child: ChangeNotifierProvider.value(
              value: app,
              child: Opacity(
                opacity: 0.9,
                child: CardTile(card: card, onTap: () {}),
              ),
            ),
          ),
          childWhenDragging: Opacity(opacity: 0.3, child: child),
          child: content,
        );
      },
    );
  }
}
