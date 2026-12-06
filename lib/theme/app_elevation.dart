import 'package:material_ui/material_ui.dart';

/// Shadow tokens. The design is mostly flat: cards use borders, not
/// shadows. Shadows are only for things that sit "on top" of something.
///
/// Each token is a list of `BoxShadow`s, like a CSS `box-shadow` with
/// several layers. Use it as `BoxDecoration(boxShadow: AppElevation.raised)`.
class AppElevation {
  AppElevation._();

  /// Nothing (the default for cards and tiles).
  static const List<BoxShadow> none = [];

  /// The selected segment of a segmented control, the switch thumb.
  static const List<BoxShadow> raised = [
    BoxShadow(color: Color(0x14000000), blurRadius: 3, offset: Offset(0, 1)),
  ];

  /// The 58mm receipt paper strip.
  static const List<BoxShadow> paper = [
    BoxShadow(color: Color(0x0F000000), blurRadius: 8, offset: Offset(0, 2)),
  ];

  /// Dialogs.
  static const List<BoxShadow> dialog = [
    BoxShadow(color: Color(0x33000000), blurRadius: 32, offset: Offset(0, 12)),
  ];
}
