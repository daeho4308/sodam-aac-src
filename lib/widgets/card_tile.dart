import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';

/// 의사소통 카드 타일. 사진 > 이모지 > 텍스트 순으로 표시한다.
///
/// 누르면 살짝 줄었다가 튀어오르는 애니메이션으로 어떤 카드를 눌렀는지
/// 분명하게 보여준다.
class CardTile extends StatefulWidget {
  const CardTile({
    super.key,
    required this.card,
    required this.onTap,
    this.compact = false,
    this.showEditBadge = false,
  });

  final CardItem card;
  final VoidCallback onTap;

  /// 문장 스트립 등 작은 크기로 그릴 때 true.
  final bool compact;

  /// 편집 모드에서 연필 배지 표시.
  final bool showEditBadge;

  @override
  State<CardTile> createState() => _CardTileState();
}

class _CardTileState extends State<CardTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );

  late final Animation<double> _scale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(begin: 1.0, end: 0.85)
          .chain(CurveTween(curve: Curves.easeOut)),
      weight: 35,
    ),
    TweenSequenceItem(
      tween: Tween(begin: 0.85, end: 1.08)
          .chain(CurveTween(curve: Curves.easeOut)),
      weight: 35,
    ),
    TweenSequenceItem(
      tween: Tween(begin: 1.08, end: 1.0)
          .chain(CurveTween(curve: Curves.easeIn)),
      weight: 30,
    ),
  ]).animate(_controller);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTap() {
    _controller.forward(from: 0);
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final card = widget.card;
    final compact = widget.compact;
    final color = Color(card.colorValue);
    final borderColor =
        HSLColor.fromColor(color).withLightness(0.55).toColor();

    return ScaleTransition(
      scale: _scale,
      // 숨긴 카드는 편집 모드에서만 보이며 흐리게 표시된다.
      child: Opacity(
        opacity: card.hidden ? 0.45 : 1.0,
        child: Material(
        color: color,
        borderRadius: BorderRadius.circular(compact ? 8 : 14),
        child: InkWell(
          onTap: _handleTap,
          borderRadius: BorderRadius.circular(compact ? 8 : 14),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(compact ? 8 : 14),
              border: Border.all(color: borderColor, width: compact ? 1 : 2),
            ),
            padding: EdgeInsets.all(compact ? 2 : 6),
            child: Stack(
              children: [
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Expanded(
                      child: _CardVisual(card: card, compact: compact),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        card.label,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: compact ? 12 : 18,
                          fontWeight: FontWeight.w700,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                  ],
                ),
                if (widget.showEditBadge)
                  const Positioned(
                    top: 0,
                    right: 0,
                    child: Icon(Icons.edit, size: 18, color: Colors.black45),
                  ),
                if (card.audioFile != null && !compact)
                  const Positioned(
                    bottom: 0,
                    right: 0,
                    child: Icon(Icons.mic, size: 16, color: Colors.black45),
                  ),
                if (card.hidden)
                  const Positioned(
                    top: 0,
                    left: 0,
                    child: Icon(Icons.visibility_off,
                        size: 16, color: Colors.black45),
                  ),
                // '안 돼요' 표시: 카드 전체에 금지 기호를 덧씌운다.
                if (card.blocked)
                  Positioned.fill(
                    child: FractionallySizedBox(
                      widthFactor: 0.85,
                      heightFactor: 0.85,
                      child: FittedBox(
                        child: Icon(
                          Icons.block,
                          color: Colors.red.shade700
                              .withValues(alpha: 0.65),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        ),
      ),
    );
  }
}

class _CardVisual extends StatelessWidget {
  const _CardVisual({required this.card, required this.compact});

  final CardItem card;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (card.imageFile != null) {
      return FutureBuilder<File>(
        future: context.read<AppState>().imageFile(card.imageFile!),
        builder: (context, snapshot) {
          final file = snapshot.data;
          if (file == null || !file.existsSync()) {
            return _emojiOrBlank();
          }
          // 잘리지 않게 통째로 보여주고 카드 가운데에 배치한다.
          return Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(compact ? 4 : 8),
              child: Image.file(file, fit: BoxFit.contain),
            ),
          );
        },
      );
    }
    return _emojiOrBlank();
  }

  Widget _emojiOrBlank() {
    if (card.emoji == null || card.emoji!.isEmpty) {
      return const SizedBox.shrink();
    }
    return FittedBox(
      fit: BoxFit.contain,
      child: Text(card.emoji!, style: const TextStyle(fontSize: 64)),
    );
  }
}
