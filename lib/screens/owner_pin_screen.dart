import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/services/owner_pin_service.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/widgets/app_button.dart';
import 'package:pos_flutter/widgets/number_keypad.dart';

/// Which part of the PIN flow the screen is showing.
enum _PinStep {
  /// Checking whether a PIN has been set yet.
  loading,

  /// First time: choose a PIN...
  create,

  /// ...and type it again to confirm.
  confirm,

  /// A PIN exists: type it to unlock.
  enter,
}

/// Shown in place of an owner-only section (Menu, Reports, Settings) until
/// the owner PIN is entered.
///
/// The first time, it asks the owner to choose a 4–6 digit PIN and type it
/// twice. After that it asks for the PIN. Either way, success calls
/// [onUnlocked], and the app shell switches on owner mode.
class OwnerPinScreen extends StatefulWidget {
  final OwnerPinService pinService;

  /// The section's title, e.g. "Menu management", shown where the real
  /// page's title will be.
  final String title;

  final VoidCallback onUnlocked;

  const OwnerPinScreen({
    super.key,
    required this.pinService,
    required this.title,
    required this.onUnlocked,
  });

  @override
  State<OwnerPinScreen> createState() => _OwnerPinScreenState();
}

class _OwnerPinScreenState extends State<OwnerPinScreen> {
  static const int _maxLength = 6;
  static const int _minLength = 4;

  _PinStep _step = _PinStep.loading;

  /// The digits typed so far.
  String _pin = '';

  /// While confirming a new PIN: the one typed the first time.
  String _firstPin = '';

  /// What went wrong, shown in red under the dots. Null when all is fine.
  String? _error;

  /// True while the PIN is being hashed or saved, so keys are ignored.
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadStep();
  }

  Future<void> _loadStep() async {
    try {
      final hasPin = await widget.pinService.hasPin();
      if (!mounted) return;
      setState(() => _step = hasPin ? _PinStep.enter : _PinStep.create);
    } catch (error, stackTrace) {
      debugPrint('Could not read the owner PIN: $error\n$stackTrace');
      if (!mounted) return;
      setState(() {
        _step = _PinStep.enter;
        _error = 'Could not check the PIN. Try again.';
      });
    }
  }

  // ---------- Keys ----------

  void _onDigits(String digits) {
    if (_busy || _pin.length >= _maxLength) return;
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
    if (_busy) return;
    setState(() => _pin = '');
  }

  // ---------- The main button ----------

  Future<void> _submit() async {
    switch (_step) {
      case _PinStep.loading:
        return;
      case _PinStep.create:
        setState(() {
          _firstPin = _pin;
          _pin = '';
          _step = _PinStep.confirm;
        });
      case _PinStep.confirm:
        if (_pin != _firstPin) {
          setState(() {
            _pin = '';
            _firstPin = '';
            _step = _PinStep.create;
            _error = "The PINs didn't match. Choose your PIN again.";
          });
          return;
        }
        await _run(() async {
          await widget.pinService.setFirstPin(_pin);
          widget.onUnlocked();
        }, failure: 'Could not save the PIN. Try again.');
      case _PinStep.enter:
        await _run(() async {
          final result = await widget.pinService.check(_pin);
          if (result == PinCheckResult.correct) {
            widget.onUnlocked();
            return;
          }
          final wait = widget.pinService.lockoutRemaining;
          setState(() {
            _pin = '';
            _error = wait == null
                ? 'Wrong PIN. Try again.'
                // Dart note: `.inSeconds` drops the fraction, so +1 never
                // says "0 seconds" while it's still locked.
                : 'Too many wrong PINs. Try again in '
                      '${wait.inSeconds + 1} seconds.';
          });
        }, failure: 'Could not check the PIN. Try again.');
    }
  }

  /// Runs [action] with the keys disabled, and shows [failure] if it throws.
  Future<void> _run(
    Future<void> Function() action, {
    required String failure,
  }) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (error, stackTrace) {
      debugPrint('Owner PIN: $error\n$stackTrace');
      if (mounted) setState(() => _error = failure);
    } finally {
      // After a correct PIN this screen is replaced, so it may be gone.
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    final (heading, explanation, buttonLabel) = switch (_step) {
      // A blink while the database answers "is a PIN set?".
      _PinStep.loading => ('Owner PIN', '', 'Unlock'),
      _PinStep.enter => (
        'Enter owner PIN',
        '${widget.title} is for the owner only.',
        _busy ? 'Checking…' : 'Unlock',
      ),
      _PinStep.create => (
        'Set an owner PIN',
        'Choose 4 to 6 digits. It protects the menu, reports and settings.',
        'Next',
      ),
      _PinStep.confirm => (
        'Enter the PIN again',
        'To make sure it is right.',
        _busy ? 'Saving…' : 'Save PIN',
      ),
    };

    final canSubmit =
        !_busy && _step != _PinStep.loading && _pin.length >= _minLength;

    // White, like the order screen: the grey keypad keys would almost
    // disappear on the grey app background.
    return ColoredBox(
      color: AppColors.surface,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.title, style: AppTextStyles.title),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: SizedBox(
                      width: AppSizes.pinPadWidth,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(AppSpacing.s16),
                            decoration: const BoxDecoration(
                              color: AppColors.tile,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.lock_outline,
                              size: AppSizes.iconXLarge,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.s16),
                          Text(heading, style: AppTextStyles.heading),
                          const SizedBox(height: AppSpacing.s4),
                          Text(
                            explanation,
                            textAlign: TextAlign.center,
                            style: AppTextStyles.body.copyWith(
                              color: AppColors.muted,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.s24),
                          _PinDots(length: _pin.length, maxLength: _maxLength),
                          // Room for a 2-line message, kept even when empty
                          // so the keypad doesn't jump up and down.
                          SizedBox(
                            height: AppSizes.pinMessageHeight,
                            child: Center(
                              child: Text(
                                _error ?? '',
                                textAlign: TextAlign.center,
                                style: AppTextStyles.body.copyWith(
                                  color: AppColors.danger,
                                ),
                              ),
                            ),
                          ),
                          NumberKeypad(
                            onDigits: _onDigits,
                            onBackspace: _onBackspace,
                            onClear: _onClear,
                            showDoubleZero: false,
                          ),
                          const SizedBox(height: AppSpacing.s16),
                          SizedBox(
                            width: double.infinity,
                            child: AppButton(
                              label: buttonLabel,
                              size: AppButtonSize.large,
                              onPressed: canSubmit ? _submit : null,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One dot per possible digit: filled for each digit typed, outlined for
/// the rest. The digits themselves are never shown.
class _PinDots extends StatelessWidget {
  final int length;
  final int maxLength;

  const _PinDots({required this.length, required this.maxLength});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$length digits entered',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < maxLength; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.s12),
            Container(
              width: AppSizes.pinDot,
              height: AppSizes.pinDot,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < length ? AppColors.ink : AppColors.surface,
                border: Border.all(
                  color: i < length ? AppColors.ink : AppColors.borderStrong,
                  width: AppSizes.borderWidth,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
