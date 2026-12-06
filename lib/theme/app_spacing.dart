/// Spacing and size values, so layouts stay consistent.
///
/// Dart note: `double` is a decimal number. Flutter measures sizes in
/// "logical pixels" (like CSS px), so 16.0 here is similar to 16px.
class AppSpacing {
  AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;

  /// Smallest size for anything a cashier taps (see UI guidelines).
  static const double minTapTarget = 56;

  /// Height of the big "Charge" button.
  static const double chargeButtonHeight = 72;

  static const double radius = 12;

  /// The menu grid takes about 65% of the width, the cart about 35%.
  /// Flutter's `flex` works like CSS `flex-grow`.
  static const int menuFlex = 65;
  static const int cartFlex = 35;

  /// Max width of one menu tile. The grid fits as many columns as it can.
  static const double menuTileMaxWidth = 200;

  /// Max width of the payment dialog. Wide enough for the totals on the
  /// left and the cash display, keypad and quick bill buttons on the right.
  static const double paymentDialogMaxWidth = 1180;

  /// Height of the "Cash received" and "Change" boxes in the payment dialog.
  static const double cashDisplayHeight = 100;

  /// Gap between keys on the number keypad.
  static const double keypadGap = 8;

  /// Height of the keypad + quick bill buttons block in the payment dialog.
  /// 5 quick buttons × 56 + 4 gaps × 8 = 312. The keypad's 4 rows share the
  /// same height, so each key is 72px tall.
  static const double cashKeypadHeight = 312;

  /// Width of the quick bill buttons column next to the keypad.
  static const double quickCashColumnWidth = 150;

  /// Space around the text on the receipt preview "paper".
  static const double receiptPaperPadding = 20;

  /// Width of the "New Order" button on the order-complete screen.
  static const double newOrderButtonWidth = 360;

  /// Width of the "View Receipt" button next to it.
  static const double viewReceiptButtonWidth = 300;
}
