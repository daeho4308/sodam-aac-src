import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import 'arasaac_search_dialog.dart';

/// 카드 추가/수정 시트. [existing]이 null이면 새 카드.
/// [categoryId]가 null이면 핵심낱말 카드.
Future<void> showCardEditSheet(
  BuildContext context, {
  CardItem? existing,
  String? categoryId,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => ChangeNotifierProvider.value(
      value: context.read<AppState>(),
      child: _CardEditSheet(existing: existing, categoryId: categoryId),
    ),
  );
}

class _CardEditSheet extends StatefulWidget {
  const _CardEditSheet({this.existing, this.categoryId});

  final CardItem? existing;
  final String? categoryId;

  @override
  State<_CardEditSheet> createState() => _CardEditSheetState();
}

class _CardEditSheetState extends State<_CardEditSheet> {
  late final TextEditingController _label;
  late final TextEditingController _speak;
  late final TextEditingController _emoji;
  String? _imageFile;
  String? _imageSource;
  int? _imageSourceId;
  String? _audioFile;
  bool _hidden = false;
  bool _blocked = false;
  late int _color;
  final _picker = ImagePicker();

  final AudioRecorder _recorder = AudioRecorder();
  bool _isRecording = false;
  String? _pendingSoundName;

  bool get isNew => widget.existing == null;

  @override
  void initState() {
    super.initState();
    final c = widget.existing;
    _label = TextEditingController(text: c?.label ?? '');
    _speak = TextEditingController(text: c?.speakText ?? '');
    _emoji = TextEditingController(text: c?.emoji ?? '');
    _imageFile = c?.imageFile;
    _imageSource = c?.imageSource;
    _imageSourceId = c?.imageSourceId;
    _audioFile = c?.audioFile;
    _hidden = c?.hidden ?? false;
    _blocked = c?.blocked ?? false;
    _color = c?.colorValue ?? AacPalette.noun;
  }

  @override
  void dispose() {
    _label.dispose();
    _speak.dispose();
    _emoji.dispose();
    _recorder.dispose();
    super.dispose();
  }

  Future<void> _toggleRecording() async {
    final app = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    if (_isRecording) {
      final path = await _recorder.stop();
      if (!mounted) return;
      setState(() {
        _isRecording = false;
        if (path != null) _audioFile = _pendingSoundName;
      });
      return;
    }
    try {
      if (!await _recorder.hasPermission()) {
        messenger.showSnackBar(
          const SnackBar(content: Text('녹음하려면 마이크 권한이 필요해요.')),
        );
        return;
      }
      final (path, name) = await app.store.newSoundPath();
      _pendingSoundName = name;
      await _recorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc),
        path: path,
      );
      if (!mounted) return;
      setState(() => _isRecording = true);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('이 기기에서는 녹음을 사용할 수 없어요.')),
      );
    }
  }

  Future<void> _playRecording() async {
    if (_audioFile == null) return;
    final app = context.read<AppState>();
    final file = await app.store.soundFile(_audioFile!);
    if (await file.exists()) {
      await app.sound.play(file);
    }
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
      initialQuery: _label.text.trim(),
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
    final label = _label.text.trim();
    if (label.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('낱말을 입력해 주세요.')),
      );
      return;
    }
    final app = context.read<AppState>();
    final card = widget.existing?.copy() ?? CardItem(label: label);
    if (_isRecording) {
      await _recorder.stop();
      if (_pendingSoundName != null) _audioFile = _pendingSoundName;
    }
    card
      ..label = label
      ..speakText = _speak.text.trim().isEmpty ? null : _speak.text.trim()
      ..emoji = _emoji.text.trim().isEmpty ? null : _emoji.text.trim()
      ..imageFile = _imageFile
      ..imageSource = _imageFile == null ? null : _imageSource
      ..imageSourceId = _imageFile == null ? null : _imageSourceId
      ..audioFile = _audioFile
      ..hidden = _hidden
      ..blocked = _blocked
      ..colorValue = _color;
    await app.upsertCard(card: card, categoryId: widget.categoryId);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('카드 삭제'),
        content: Text('"${widget.existing!.label}" 카드를 삭제할까요?'),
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
    await app.deleteCard(
      cardId: widget.existing!.id,
      categoryId: widget.categoryId,
    );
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
              isNew ? '카드 추가' : '카드 수정',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _label,
              decoration: const InputDecoration(
                labelText: '낱말 (카드에 표시)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _speak,
              decoration: const InputDecoration(
                labelText: '말할 문구 (비우면 낱말 그대로)',
                hintText: '예: 물 주세요',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                SizedBox(
                  width: 120,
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
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  children: [
                    Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: FutureBuilder<File>(
                        key: ValueKey(_imageFile),
                        future:
                            context.read<AppState>().imageFile(_imageFile!),
                        builder: (context, snapshot) {
                          final file = snapshot.data;
                          if (file == null || !file.existsSync()) {
                            return const SizedBox.shrink();
                          }
                          return Image.file(file, fit: BoxFit.contain);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '사진이 있으면 입력한 이미지보다 사진이 먼저 표시돼요.',
                        style: TextStyle(
                            color: Colors.grey.shade600, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            const Text('목소리 녹음'),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: _toggleRecording,
                  icon: Icon(
                    _isRecording ? Icons.stop_circle : Icons.mic,
                    color: Colors.red.shade600,
                  ),
                  label: Text(_isRecording ? '녹음 끝내기' : '녹음하기'),
                  style: _isRecording
                      ? OutlinedButton.styleFrom(
                          backgroundColor: Colors.red.shade50)
                      : null,
                ),
                if (_audioFile != null && !_isRecording) ...[
                  OutlinedButton.icon(
                    onPressed: _playRecording,
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('들어보기'),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _audioFile = null),
                    child: const Text('녹음 지우기'),
                  ),
                ],
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                _isRecording
                    ? '녹음 중이에요... 말한 뒤 "녹음 끝내기"를 누르세요.'
                    : '녹음이 있으면 기계 음성 대신 이 목소리로 말해요.',
                style: TextStyle(
                  color: _isRecording
                      ? Colors.red.shade600
                      : Colors.grey.shade600,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('카드 숨기기'),
              subtitle: const Text('소통판에서 안 보이게 해요. 편집 모드에서 다시 켤 수 있어요.'),
              value: _hidden,
              onChanged: (v) => setState(() => _hidden = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text("'안 돼요' 표시"),
              subtitle: const Text(
                  '카드 위에 금지 표시를 덧씌워요. 카드는 보이지만 눌러도 '
                  '문장에 들어가지 않아, "지금은 안 돼요"를 알려줄 수 있어요.'),
              value: _blocked,
              onChanged: (v) => setState(() => _blocked = v),
            ),
            const SizedBox(height: 8),
            const Text('카드 색'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                for (final value in AacPalette.all)
                  Tooltip(
                    message: AacPalette.names[value] ?? '',
                    child: GestureDetector(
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
                        child: _color == value
                            ? const Icon(Icons.check, color: Colors.black54)
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                if (!isNew) ...[
                  // 순서 이동
                  IconButton.outlined(
                    tooltip: '앞으로 이동',
                    onPressed: () => context.read<AppState>().moveCard(
                          cardId: widget.existing!.id,
                          categoryId: widget.categoryId,
                          delta: -1,
                        ),
                    icon: const Icon(Icons.arrow_back),
                  ),
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    tooltip: '뒤로 이동',
                    onPressed: () => context.read<AppState>().moveCard(
                          cardId: widget.existing!.id,
                          categoryId: widget.categoryId,
                          delta: 1,
                        ),
                    icon: const Icon(Icons.arrow_forward),
                  ),
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: _delete,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('삭제'),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.red.shade600,
                    ),
                  ),
                ],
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
