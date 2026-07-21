import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';

/// 보호자 확인 게이트: 아동이 실수로 설정에 들어가지 않도록 한다.
/// 통과하면 true.
///
/// - 보호자 PIN이 설정돼 있으면 PIN(4자리) 입력으로 확인하고,
///   5회 틀리면 곱셈 문제로 대신 확인한다 (PIN 분실 대비).
/// - PIN이 없으면 곱셈 문제의 답(두 자리)을 숫자 패드로 입력한다.
/// - 한 번 통과하면 [AppState.gateGrace] 동안 다시 묻지 않는다.
Future<bool> showParentGate(BuildContext context) async {
  final app = context.read<AppState>();
  if (app.gateRecentlyPassed) {
    app.markGatePassed(); // 쓸 때마다 유지 시간을 연장한다.
    return true;
  }
  final result = await showDialog<bool>(
    context: context,
    builder: (_) => _ParentGateDialog(pin: app.settings.parentPin),
  );
  if (result == true) app.markGatePassed();
  return result == true;
}

class _ParentGateDialog extends StatefulWidget {
  const _ParentGateDialog({this.pin});

  /// 설정된 보호자 PIN. null이면 곱셈 문제만 낸다.
  final String? pin;

  @override
  State<_ParentGateDialog> createState() => _ParentGateDialogState();
}

class _ParentGateDialogState extends State<_ParentGateDialog> {
  final _random = Random();
  late int _a;
  late int _b;
  String _input = '';
  bool _wrong = false;

  /// PIN 모드 여부. 5회 틀리면 곱셈 모드로 넘어간다.
  late bool _pinMode = widget.pin != null;
  int _pinFails = 0;
  static const _maxPinFails = 5;

  int get _slotCount => _pinMode ? 4 : 2;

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
    if (_input.length >= _slotCount) return;
    setState(() {
      _input += '$digit';
      _wrong = false;
    });
    if (_input.length < _slotCount) return;

    if (_pinMode) {
      if (_input == widget.pin) {
        Navigator.of(context).pop(true);
        return;
      }
      setState(() {
        _pinFails++;
        _wrong = true;
        _input = '';
        if (_pinFails >= _maxPinFails) {
          // PIN을 잊었을 수 있으니 곱셈 문제로 대신 확인한다.
          _pinMode = false;
          _newProblem();
        }
      });
      return;
    }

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

  String? get _message {
    if (_pinMode) {
      if (_wrong) return '틀렸어요 ($_pinFails/$_maxPinFails)';
      return null;
    }
    if (widget.pin != null) {
      // PIN 5회 실패로 곱셈으로 넘어온 상태.
      return 'PIN을 $_maxPinFails번 틀려서 곱셈 문제로 확인해요.';
    }
    if (_wrong) return '틀렸어요. 새 문제를 풀어 주세요.';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('보호자 확인'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _pinMode ? 'PIN을 입력하세요' : '$_a × $_b = ?',
            style: TextStyle(
              fontSize: _pinMode ? 18 : 30,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          // 입력 표시 슬롯 (PIN은 4자리 ●, 곱셈 답은 2자리 숫자)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < _slotCount; i++)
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
                    i < _input.length ? (_pinMode ? '●' : _input[i]) : '',
                    style: const TextStyle(
                        fontSize: 26, fontWeight: FontWeight.bold),
                  ),
                ),
            ],
          ),
          SizedBox(
            height: 24,
            child: _message != null
                ? Text(
                    _message!,
                    style: TextStyle(
                        color: _wrong
                            ? Colors.red.shade600
                            : Colors.grey.shade600,
                        fontSize: 13),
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
