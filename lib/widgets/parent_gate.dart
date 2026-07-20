import 'dart:math';

import 'package:flutter/material.dart';

/// 보호자 확인 게이트: 아동이 실수로 설정에 들어가지 않도록
/// 곱셈 문제의 답(두 자리)을 숫자 패드로 직접 입력하게 한다.
/// 통과하면 true.
Future<bool> showParentGate(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (_) => const _ParentGateDialog(),
  );
  return result == true;
}

class _ParentGateDialog extends StatefulWidget {
  const _ParentGateDialog();

  @override
  State<_ParentGateDialog> createState() => _ParentGateDialogState();
}

class _ParentGateDialogState extends State<_ParentGateDialog> {
  final _random = Random();
  late int _a;
  late int _b;
  String _input = '';
  bool _wrong = false;

  @override
  void initState() {
    super.initState();
    _newProblem();
  }

  /// 답이 항상 두 자리(10~81)가 되도록 문제를 만든다.
  void _newProblem() {
    do {
      _a = _random.nextInt(8) + 2; // 2~9
      _b = _random.nextInt(8) + 2;
    } while (_a * _b < 10);
    _input = '';
  }

  void _tapDigit(int digit) {
    if (_input.length >= 2) return;
    setState(() {
      _input += '$digit';
      _wrong = false;
    });
    if (_input.length < 2) return;

    if (int.parse(_input) == _a * _b) {
      Navigator.of(context).pop(true);
    } else {
      // 틀리면 새 문제로 바꿔서 연속 시도로 못 뚫게 한다.
      setState(() {
        _wrong = true;
        _newProblem();
      });
    }
  }

  void _backspace() {
    if (_input.isEmpty) return;
    setState(() {
      _input = _input.substring(0, _input.length - 1);
      _wrong = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('보호자 확인'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$_a × $_b = ?',
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          // 입력 표시: 두 자리 슬롯
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < 2; i++)
                Container(
                  width: 44,
                  height: 56,
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: _wrong
                          ? Colors.red.shade400
                          : Colors.grey.shade400,
                      width: 2,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    i < _input.length ? _input[i] : '',
                    style: const TextStyle(
                        fontSize: 26, fontWeight: FontWeight.bold),
                  ),
                ),
            ],
          ),
          SizedBox(
            height: 24,
            child: _wrong
                ? Text(
                    '틀렸어요. 새 문제를 풀어 주세요.',
                    style: TextStyle(
                        color: Colors.red.shade600, fontSize: 13),
                  )
                : null,
          ),
          // 숫자 패드
          SizedBox(
            width: 232,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final digit in [1, 2, 3, 4, 5, 6, 7, 8, 9])
                  _DigitButton(
                    label: '$digit',
                    onTap: () => _tapDigit(digit),
                  ),
                _DigitButton(
                  label: '⌫',
                  onTap: _backspace,
                ),
                _DigitButton(
                  label: '0',
                  onTap: () => _tapDigit(0),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('취소'),
        ),
      ],
    );
  }
}

class _DigitButton extends StatelessWidget {
  const _DigitButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 68,
          height: 52,
          child: Center(
            child: Text(
              label,
              style: const TextStyle(
                  fontSize: 22, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ),
    );
  }
}
