import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';

/// A large, POS-style number keypad, used instead of the Android keyboard.
///
/// ```
///   7   8   9   ⌫
///   4   5   6   ⌫
///   1   2   3   Clear
///   [  0  ] 00  Clear      ("0" is two keys wide)
/// ```
///
/// Digits are laid out like a calculator or cash register (7-8-9 on top).
///
/// The keypad only reports which key was pressed. It doesn't know what the
/// keys are typing into, so the same widget can be used for cash amounts
/// now, and for prices or a PIN in later phases. The screen using it decides
/// what each key does to its own value.
///
/// It fills the space its parent gives it, so put it in something with a
/// fixed height (e.g. a `SizedBox`). Rows of 64–72px work best.
class NumberKeypad extends StatelessWidget {
  /// Called with "0"–"9" or "00".
  final ValueChanged<String> onDigits;
  final VoidCallback onBackspace;
  final VoidCallback onClear;

  const NumberKeypad({
    super.key,
    required this.onDigits,
    required this.onBackspace,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox.square(dimension: AppSpacing.keypadGap);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Left part: the digits, 3 columns wide.
        Expanded(
          flex: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _digitRow(['7', '8', '9']),
              gap,
              _digitRow(['4', '5', '6']),
              gap,
              _digitRow(['1', '2', '3']),
              gap,
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // flex: 2 plus the gap makes "0" exactly two keys wide.
                    Expanded(flex: 2, child: _digitKey('0')),
                    gap,
                    Expanded(child: _digitKey('00')),
                  ],
                ),
              ),
            ],
          ),
        ),
        gap,
        // Right column: backspace and clear, each two rows tall.
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _KeypadKey(
                  onPressed: onBackspace,
                  color: AppColors.keypadActionKey,
                  semanticLabel: 'Backspace',
                  child: const Icon(
                    Icons.backspace_outlined,
                    size: 32,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              gap,
              Expanded(
                child: _KeypadKey(
                  onPressed: onClear,
                  color: AppColors.keypadActionKey,
                  child: const Text('Clear', style: AppTextStyles.keypadAction),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// One row of three digit keys with gaps between them.
  Widget _digitRow(List<String> digits) {
    return Expanded(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < digits.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.keypadGap),
            Expanded(child: _digitKey(digits[i])),
          ],
        ],
      ),
    );
  }

  Widget _digitKey(String digits) {
    return _KeypadKey(
      onPressed: () => onDigits(digits),
      color: AppColors.keypadKey,
      child: Text(digits, style: AppTextStyles.keypadDigit),
    );
  }
}

/// A single key: a rounded, bordered button that fills its space.
///
/// Dart note: a class name starting with `_` is private to this file, so
/// other files can't use `_KeypadKey` by mistake. It's a building block of
/// NumberKeypad only.
class _KeypadKey extends StatelessWidget {
  final VoidCallback onPressed;
  final Color color;
  final Widget child;

  /// Read out by screen readers when the key shows an icon, not text.
  final String? semanticLabel;

  const _KeypadKey({
    required this.onPressed,
    required this.color,
    required this.child,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppSpacing.radius),
      side: const BorderSide(color: AppColors.border),
    );

    // Flutter note: Material + InkWell is the basic recipe for a custom
    // button: Material paints the background and shape, InkWell detects the
    // tap and shows the ripple. `clipBehavior` keeps the ripple inside the
    // rounded corners.
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Material(
        color: color,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: Center(child: child),
        ),
      ),
    );
  }
}
