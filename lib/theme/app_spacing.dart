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

  /// Max width of the payment dialog (two columns side by side).
  static const double paymentDialogMaxWidth = 980;

  /// Width of the "New Order" button on the order-complete screen.
  static const double newOrderButtonWidth = 360;
}
