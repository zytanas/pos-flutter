import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/services/staff_service.dart';
import 'package:pos_flutter/widgets/app_button.dart';
import 'package:pos_flutter/widgets/number_keypad.dart';
import 'package:pos_flutter/widgets/pin_dots.dart';

/// Typing the owner PIN: lock icon, heading, dots, error message, number
/// keypad and the main button. Calls [onSuccess] after a correct PIN.
///
/// Used in two places:
/// - OwnerPinScreen: unlocks owner mode (Menu, Reports, Settings) for a
///   cashier's session.
/// - The approval dialog (showOwnerApprovalDialog): approves one action,
///   such as a void.
///
/// The owner PIN itself is chosen on the lock screen the first time the
/// app runs, so here it always exists. Both places use the app's one
/// StaffService, so wrong tries add up to the same lockout everywhere.
class OwnerPinPad extends StatefulWidget {
  final StaffService staffService;

  /// The line under "Enter owner PIN", e.g. "Menu management is for the
  /// owner only."
  final String explanation;

  /// The button: "Unlock", "Approve"...
  final String submitLabel;

  /// What is being approved, for the activity log ("Void order #0024").
  /// Null when unlocking owner mode. See StaffService.checkOwnerPin.
  final String? approving;

  final VoidCallback onSuccess;

  const OwnerPinPad({
    super.key,
    required this.staffService,
    required this.explanation,
    required this.onSuccess,
    this.submitLabel = 'Unlock',
    this.approving,
  });

  @override
  State<OwnerPinPad> createState() => _OwnerPinPadState();
}

class _OwnerPinPadState extends State<OwnerPinPad> {
  /// The digits typed so far.
  String _pin = '';

  /// What went wrong, shown in red under the dots. Null when all is fine.
  String? _error;

  /// True while the PIN is being checked, so keys are ignored.
  bool _busy = false;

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
    setState(() => _busy = true);
    try {
      final service = widget.staffService;
      final result = await service.checkOwnerPin(
        _pin,
        approving: widget.approving,
      );
      if (result == PinCheckResult.correct) {
        widget.onSuccess();
        return;
      }
      if (!mounted) return;
      setState(() {
        _pin = '';
        _error = wrongPinMessage(service.lockoutRemaining);
      });
    } catch (error, stackTrace) {
      debugPrint('Owner PIN: $error\n$stackTrace');
      if (mounted) {
        setState(() => _error = 'Could not check the PIN. Try again.');
      }
    } finally {
      // After a correct PIN the pad is usually closed, so it may be gone.
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PinPadLayout(
      heading: 'Enter owner PIN',
      explanation: widget.explanation,
      length: _pin.length,
      error: _error,
      keypad: NumberKeypad(
        onDigits: _onDigits,
        onBackspace: _onBackspace,
        onClear: _onClear,
        showDoubleZero: false,
      ),
      button: AppButton(
        label: _busy ? 'Checking…' : widget.submitLabel,
        size: AppButtonSize.large,
        onPressed: !_busy && _pin.length >= PinDots.minLength ? _submit : null,
      ),
    );
  }
}

/// "Wrong PIN. Try again.", or, during a lockout, how long to wait.
String wrongPinMessage(Duration? lockoutRemaining) {
  if (lockoutRemaining == null) return 'Wrong PIN. Try again.';
  // Dart note: `.inSeconds` drops the fraction, so +1 never says
  // "0 seconds" while it's still locked.
  return 'Too many wrong PINs. Try again in '
      '${lockoutRemaining.inSeconds + 1} seconds.';
}
