import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import 'arasaac_search_dialog.dart';

/// 카테고리 추가/수정 시트. [existing]이 null이면 새 카테고리.
Future<void> showCategoryEditSheet(
  BuildContext context, {
  Category? existing,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => ChangeNotifierProvider.value(
      value: context.read<AppState>(),
      child: _CategoryEditSheet(existing: existing),
    ),
  );
}

class _CategoryEditSheet extends StatefulWidget {
  const _CategoryEditSheet({this.existing});

  final Category? existing;

  @override
  State<_CategoryEditSheet> createState() => _CategoryEditSheetState();
}

class _CategoryEditSheetState extends State<_CategoryEditSheet> {
  late final TextEditingController _name;
  late final TextEditingController _emoji;
  String? _imageFile;
  String? _imageSource;
  int? _imageSourceId;
  late int _color;
  final _picker = ImagePicker();

  bool get isNew => widget.existing == null;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.existing?.name ?? '');
    _emoji = TextEditingController(text: widget.existing?.emoji ?? '');
    _imageFile = widget.existing?.imageFile;
    _imageSource = widget.existing?.imageSource;
    _imageSourceId = widget.existing?.imageSourceId;
    _color = widget.existing?.colorValue ?? AacPalette.noun;
  }

  @override
  void dispose() {
    _name.dispose();
    _emoji.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    final app = context.read<AppState>();
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 85,
    );
    if (picked == null) return;
    final saved = await app.store.importImage(File(picked.path));
    if (!mounted) return;
    setState(() {
      _imageFile = saved;
      _imageSource = null;
      _imageSourceId = null;
    });
  }

  Future<void> _searchSymbol() async {
    final store = context.read<AppState>().store;
    final result = await showArasaacSearchDialog(
      context,
      initialQuery: _name.text.trim(),
      store: store,
    );
    if (result == null || !mounted) return;
    setState(() {
      _imageFile = result.fileName;
      _imageSource = 'arasaac';
      _imageSourceId = result.pictogramId;
    });
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('카테고리 이름을 입력해 주세요.')),
      );
      return;
    }
    final app = context.read<AppState>();
    final category = widget.existing ?? Category(name: name);
    category
      ..name = name
      ..emoji = _emoji.text.trim().isEmpty ? null : _emoji.text.trim()
      ..imageFile = _imageFile
      ..imageSource = _imageFile == null ? null : _imageSource
      ..imageSourceId = _imageFile == null ? null : _imageSourceId
      ..colorValue = _color;
    await app.upsertCategory(category);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final count = widget.existing!.cards.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('카테고리 삭제'),
        content: Text(
          '"${widget.existing!.name}" 카테고리와 카드 $count장을 모두 삭제할까요?\n'
          '되돌릴 수 없습니다.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final app = context.read<AppState>();
    await app.deleteCategory(widget.existing!.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isNew ? '카테고리 추가' : '카테고리 수정',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              decoration: const InputDecoration(
                labelText: '이름',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                SizedBox(
                  width: 110,
                  child: TextField(
                    controller: _emoji,
                    decoration: const InputDecoration(
                      labelText: '이미지',
                      hintText: '🍚',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _pickImage(ImageSource.gallery),
                        icon: const Icon(Icons.photo),
                        label: const Text('사진'),
                      ),
                      if (Platform.isAndroid || Platform.isIOS)
                        OutlinedButton.icon(
                          onPressed: () => _pickImage(ImageSource.camera),
                          icon: const Icon(Icons.photo_camera),
                          label: const Text('카메라'),
                        ),
                      OutlinedButton.icon(
                        onPressed: _searchSymbol,
                        icon: const Icon(Icons.image_search),
                        label: const Text('이미지 찾기'),
                      ),
                      if (_imageFile != null)
                        TextButton(
                          onPressed: () => setState(() {
                            _imageFile = null;
                            _imageSource = null;
                            _imageSourceId = null;
                          }),
                          child: const Text('사진 지우기'),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            if (_imageFile != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '사진이 있으면 입력한 이미지보다 사진이 먼저 표시돼요.',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                ),
              ),
            const SizedBox(height: 16),
            const Text('색'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              children: [
                for (final value in AacPalette.all)
                  GestureDetector(
                    onTap: () => setState(() => _color = value),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Color(value),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _color == value
                              ? Colors.black87
                              : Colors.grey.shade300,
                          width: _color == value ? 3 : 1,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                if (!isNew)
                  TextButton.icon(
                    onPressed: _delete,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('삭제'),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.red.shade600,
                    ),
                  ),
                const Spacer(),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('취소'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _save,
                  child: const Text('저장'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
