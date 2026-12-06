import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';

/// A large, POS-style number keypad, used instead of the Android keyboard.
///
/// ```
///   1   2   3
///   4   5   6
///   7   8   9
///   00  0   ⌫      (long-press ⌫ to clear everything)
/// ```
///
/// Keys are grey tiles, 54px tall, as in Design system.png.
///
/// The keypad only reports which key was pressed. It doesn't know what the
/// keys are typing into, so the same widget can be used for cash amounts
/// now, and for prices or a PIN in later phases. The screen using it decides
/// what each key does to its own value.
///
/// It is as tall as its 4 rows (4 × 54 + 3 gaps) and as wide as its parent.
class NumberKeypad extends StatelessWidget {
  /// Called with "0"–"9" or "00".
  final ValueChanged<String> onDigits;
  final VoidCallback onBackspace;

  /// Called when ⌫ is long-pressed. The design has no separate Clear key.
  final VoidCallback onClear;

  /// Show the "00" key (for money). Turn it off for a PIN; the spot stays
  /// empty so the 0 key doesn't move.
  final bool showDoubleZero;

  const NumberKeypad({
    super.key,
    required this.onDigits,
    required this.onBackspace,
    required this.onClear,
    this.showDoubleZero = true,
  });

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: AppSpacing.s8);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _row([_digitKey('1'), _digitKey('2'), _digitKey('3')]),
        gap,
        _row([_digitKey('4'), _digitKey('5'), _digitKey('6')]),
        gap,
        _row([_digitKey('7'), _digitKey('8'), _digitKey('9')]),
        gap,
        _row([
          if (showDoubleZero) _digitKey('00') else const SizedBox.shrink(),
          _digitKey('0'),
          _KeypadKey(
            onPressed: onBackspace,
            onLongPress: onClear,
            semanticLabel: 'Backspace. Long-press to clear',
            child: const Icon(
              Icons.backspace_outlined,
              size: AppSizes.iconLarge,
              color: AppColors.ink,
            ),
          ),
        ]),
      ],
    );
  }

  /// One row of three equally wide keys with gaps between them.
  Widget _row(List<Widget> keys) {
    return SizedBox(
      height: AppSizes.keypadKey,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < keys.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.s8),
            Expanded(child: keys[i]),
          ],
        ],
      ),
    );
  }

  Widget _digitKey(String digits) {
    return _KeypadKey(
      onPressed: () => onDigits(digits),
      child: Text(digits, style: AppTextStyles.keypadKey),
    );
  }
}

/// A single key: a rounded grey tile that fills its space.
///
/// Dart note: a class name starting with `_` is private to this file, so
/// other files can't use `_KeypadKey` by mistake. It's a building block of
/// NumberKeypad only.
class _KeypadKey extends StatelessWidget {
  final VoidCallback onPressed;
  final VoidCallback? onLongPress;
  final Widget child;

  /// Read out by screen readers when the key shows an icon, not text.
  final String? semanticLabel;

  const _KeypadKey({
    required this.onPressed,
    required this.child,
    this.onLongPress,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    // Flutter note: Material + InkWell is the basic recipe for a custom
    // button: Material paints the background and shape, InkWell detects the
    // tap and shows the ripple. `clipBehavior` keeps the ripple inside the
    // rounded corners.
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Material(
        color: AppColors.tile,
        borderRadius: AppRadius.button,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          onLongPress: onLongPress,
          child: Center(child: child),
        ),
      ),
    );
  }
}
