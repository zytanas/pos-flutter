import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/widgets/app_button.dart';
import 'package:pos_flutter/widgets/number_keypad.dart';
import 'package:pos_flutter/widgets/pin_dots.dart';

/// Choosing a new 4–6 digit PIN: type it, then type it again to confirm.
/// When both match, [onChosen] is called with the PIN (to hash and save
/// it). If [onChosen] throws, [failure] is shown and the pad starts over.
///
/// Used for the owner's first PIN (lock screen), a new cashier, resetting
/// a cashier's PIN, changing the owner PIN and recovering it.
class NewPinPad extends StatefulWidget {
  /// "Choose your owner PIN", "Choose a PIN for Ana".
  final String heading;
  final String explanation;

  /// The button on the confirm step: "Save PIN".
  final String submitLabel;

  final Future<void> Function(String pin) onChosen;
  final String failure;

  const NewPinPad({
    super.key,
    required this.heading,
    required this.explanation,
    required this.onChosen,
    this.submitLabel = 'Save PIN',
    this.failure = 'Could not save the PIN. Try again.',
  });

  @override
  State<NewPinPad> createState() => _NewPinPadState();
}

class _NewPinPadState extends State<NewPinPad> {
  String _pin = '';

  /// The PIN typed the first time, or null while on the first step.
  String? _firstPin;
  String? _error;
  bool _busy = false;

  bool get _confirming => _firstPin != null;

  void _onDigits(String digits) {
    if (_busy || _pin.length >= PinDots.maxLength) return;
    setState(() {
      _pin += digits;
      _error = null;
    });
  }

  void _onBackspace() {
    if (_busy || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  void _onClear() {
    if (!_busy) setState(() => _pin = '');
  }

  Future<void> _submit() async {
    final first = _firstPin;
    if (first == null) {
      setState(() {
        _firstPin = _pin;
        _pin = '';
      });
      return;
    }
    if (_pin != first) {
      setState(() {
        _pin = '';
        _firstPin = null;
        _error = "The PINs didn't match. Choose the PIN again.";
      });
      return;
    }

    setState(() => _busy = true);
    try {
      await widget.onChosen(_pin);
    } catch (error, stackTrace) {
      debugPrint('New PIN: $error\n$stackTrace');
      if (mounted) {
        setState(() {
          _pin = '';
          _firstPin = null;
          _error = widget.failure;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final String buttonLabel;
    if (!_confirming) {
      buttonLabel = 'Next';
    } else {
      buttonLabel = _busy ? 'Saving…' : widget.submitLabel;
    }
    return PinPadLayout(
      icon: Icons.pin_outlined,
      heading: _confirming ? 'Enter the PIN again' : widget.heading,
      explanation: _confirming
          ? 'To make sure it is right.'
          : widget.explanation,
      length: _pin.length,
      error: _error,
      keypad: NumberKeypad(
        onDigits: _onDigits,
        onBackspace: _onBackspace,
        onClear: _onClear,
        showDoubleZero: false,
      ),
      button: AppButton(
        label: buttonLabel,
        size: AppButtonSize.large,
        onPressed: !_busy && _pin.length >= PinDots.minLength ? _submit : null,
      ),
    );
  }
}
