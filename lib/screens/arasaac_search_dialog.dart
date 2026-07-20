import 'package:flutter/material.dart';

import '../services/arasaac_service.dart';
import '../services/board_store.dart';

/// 상징 선택 결과: 저장된 파일명과 ARASAAC 픽토그램 ID.
typedef ArasaacPick = ({String fileName, int pictogramId});

/// ARASAAC 상징 검색 다이얼로그를 띄운다.
/// 상징을 고르면 images/ 디렉터리에 저장한 뒤 결과를 돌려주고,
/// 취소하면 null.
Future<ArasaacPick?> showArasaacSearchDialog(
  BuildContext context, {
  required String initialQuery,
  required BoardStore store,
}) {
  return showDialog<ArasaacPick>(
    context: context,
    builder: (_) =>
        _ArasaacSearchDialog(initialQuery: initialQuery, store: store),
  );
}

class _ArasaacSearchDialog extends StatefulWidget {
  const _ArasaacSearchDialog({
    required this.initialQuery,
    required this.store,
  });

  final String initialQuery;
  final BoardStore store;

  @override
  State<_ArasaacSearchDialog> createState() => _ArasaacSearchDialogState();
}

class _ArasaacSearchDialogState extends State<_ArasaacSearchDialog> {
  final _service = ArasaacService();
  late final TextEditingController _query =
      TextEditingController(text: widget.initialQuery);

  List<ArasaacPictogram>? _results;
  bool _searching = false;
  bool _downloading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.initialQuery.trim().isNotEmpty) {
      _search();
    }
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final results = await _service.search(_query.text);
      if (!mounted) return;
      setState(() {
        _results = results;
        _searching = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _searching = false;
        _error = '검색에 실패했어요. 인터넷 연결을 확인해 주세요.';
      });
    }
  }

  Future<void> _pick(ArasaacPictogram pictogram) async {
    setState(() => _downloading = true);
    try {
      final bytes = await _service.download(pictogram.id);
      final fileName = await widget.store.importImageBytes(bytes);
      if (!mounted) return;
      Navigator.of(context)
          .pop((fileName: fileName, pictogramId: pictogram.id));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _error = '상징을 내려받지 못했어요. 인터넷 연결을 확인해 주세요.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('이미지 찾기'),
      content: SizedBox(
        width: 480,
        height: 420,
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _query,
                    decoration: const InputDecoration(
                      hintText: '낱말 검색 (예: 강아지)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onSubmitted: (_) => _search(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: _searching ? null : _search,
                  icon: const Icon(Icons.search),
                  label: const Text('검색'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(child: _buildBody()),
            const SizedBox(height: 8),
            Text(
              '상징: ARASAAC (arasaac.org) · 아라곤 정부 · CC BY-NC-SA',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed:
              _downloading ? null : () => Navigator.of(context).pop(),
          child: const Text('취소'),
        ),
      ],
    );
  }

  Widget _buildBody() {
    if (_searching || _downloading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Text(_error!, textAlign: TextAlign.center),
      );
    }
    final results = _results;
    if (results == null) {
      return const Center(child: Text('낱말을 입력하고 검색해 보세요.'));
    }
    if (results.isEmpty) {
      return const Center(
        child: Text(
          '검색 결과가 없어요.\n다른 낱말로 검색해 보세요.',
          textAlign: TextAlign.center,
        ),
      );
    }
    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 110,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemCount: results.length,
      itemBuilder: (context, index) {
        final pictogram = results[index];
        return Tooltip(
          message: pictogram.keyword,
          child: InkWell(
            onTap: () => _pick(pictogram),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(8),
              ),
              padding: const EdgeInsets.all(4),
              child: Image.network(
                ArasaacService.thumbnailUrl(pictogram.id),
                fit: BoxFit.contain,
                loadingBuilder: (context, child, progress) =>
                    progress == null
                        ? child
                        : const Center(
                            child: SizedBox(
                              width: 20,
                              height: 20,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                errorBuilder: (context, error, stack) =>
                    const Icon(Icons.broken_image, color: Colors.grey),
              ),
            ),
          ),
        );
      },
    );
  }
}
