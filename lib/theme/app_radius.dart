import 'package:material_ui/material_ui.dart';

/// Corner radius tokens (Design system.png, "Radius").
///
/// Each one is a ready-made `BorderRadius`, so you can write
/// `borderRadius: AppRadius.card` directly.
///
/// Dart note: `static final` (instead of `static const`) is used because
/// `BorderRadius.circular(...)` is a constructor call that Dart can't run at
/// compile time. `final` means "set once, never reassigned", like a JS const.
class AppRadius {
  AppRadius._();

  /// Status chips, small count badges.
  static const double chipValue = 6;

  /// Text inputs, small buttons, segments inside a segmented control.
  static const double inputValue = 10;

  /// Buttons and cards.
  static const double cardValue = 12;

  /// Menu tiles.
  static const double tileValue = 14;

  /// Dialogs.
  static const double dialogValue = 20;

  static final BorderRadius chip = BorderRadius.circular(chipValue);
  static final BorderRadius input = BorderRadius.circular(inputValue);
  static final BorderRadius button = BorderRadius.circular(cardValue);
  static final BorderRadius card = BorderRadius.circular(cardValue);
  static final BorderRadius tile = BorderRadius.circular(tileValue);
  static final BorderRadius dialog = BorderRadius.circular(dialogValue);

  /// Fully rounded ends (the ×2 quantity badge, switch track).
  static final BorderRadius pill = BorderRadius.circular(999);
}
