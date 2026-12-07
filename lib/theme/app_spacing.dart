/// Spacing steps (4px grid) and fixed component sizes.
///
/// The names are the pixel values, so `AppSpacing.s16` is the "16" from the
/// Figma spacing tokens. Only use these steps for gaps and padding.
///
/// Dart note: `double` is a decimal number. Flutter measures sizes in
/// "logical pixels" (like CSS px), so 16 here is similar to 16px.
class AppSpacing {
  AppSpacing._();

  static const double s4 = 4;
  static const double s8 = 8;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s24 = 24;
  static const double s32 = 32;
}

/// Fixed sizes of components (heights, widths, icon sizes).
class AppSizes {
  AppSizes._();

  /// Square icon buttons (+, −, edit, delete).
  static const double iconButton = 44;

  /// Small buttons and controls: quick bill buttons, category tabs,
  /// search field, small segmented controls.
  static const double buttonSmall = 44;

  /// Regular main action buttons (Cancel, Hold, Print receipt).
  static const double button = 52;

  /// The biggest money actions (Charge, Confirm payment, New order).
  static const double buttonLarge = 56;

  /// Text inputs.
  static const double input = 48;

  /// Number keypad keys.
  static const double keypadKey = 54;

  /// Navigation rail.
  static const double navRailWidth = 84;

  /// One item in the navigation rail (icon + label), and the amber app
  /// icon at its top.
  static const double navItemHeight = 60;
  static const double appIcon = 44;

  /// Cart panel on the order screen.
  static const double cartPanelWidth = 400;

  /// Menu grid: always 4 columns of text-only tiles, each this tall.
  static const int menuGridColumns = 4;
  static const double menuTileHeight = 150;

  /// Search field next to the "Menu" title.
  static const double searchFieldWidth = 300;

  /// The quantity number between − and + on a cart item.
  static const double cartQuantityWidth = 36;

  /// Payment dialog (Payment.png): 1000×680, with the 400px order summary
  /// on the left. It shrinks if the Android keyboard needs the room.
  static const double paymentDialogWidth = 1000;
  static const double paymentDialogHeight = 680;
  static const double paymentSummaryWidth = 400;

  /// "Cash received" and "Change" boxes in the payment dialog.
  static const double cashDisplayHeight = 80;

  /// The size/add-on picker on the order screen.
  static const double optionsDialogWidth = 560;

  /// Menu management (Menu management.png): the categories column on the
  /// left, each category row in it, and the minimum height of an item row.
  static const double categoryColumnWidth = 220;
  static const double categoryRowHeight = 48;
  static const double manageItemRowHeight = 72;

  /// Messages that pop up at the bottom ("Café Latte saved.").
  static const double snackBarWidth = 400;

  /// The Add / Edit category dialog.
  static const double categoryDialogWidth = 440;

  /// The Edit item panel on the right of Menu management.
  static const double editPanelWidth = 400;

  /// The amber "Owner mode" pill (Menu management.png).
  static const double ownerBadgeHeight = 32;

  /// Sales history (Sales history.png): each row of the table (also the
  /// tap target, so at least 56), and the date and payment filters.
  static const double tableRowHeight = 56;
  static const double tableHeaderHeight = 44;
  static const double historyDateFilterWidth = 360;
  static const double historyPaymentFilterWidth = 180;

  /// The order detail panel on the right of Sales history.
  static const double saleDetailPanelWidth = 360;

  /// The Void / Refund dialog (reason picker and amount).
  static const double reverseDialogWidth = 520;

  /// Settings: the section list on the left (as wide as Menu
  /// management's category column) and each row in it (56, so it's a
  /// comfortable tap target), and the most a form grows to on wide
  /// screens. Settings → Receipt's preview uses [receiptPanelWidth].
  static const double settingsNavWidth = 220;
  static const double settingsNavRowHeight = 56;
  static const double settingsFormMaxWidth = 560;

  /// The owner PIN screen: the keypad column, and each PIN dot.
  static const double pinPadWidth = 320;
  static const double pinDot = 14;

  /// Room under the dots for a 2-line error ("Wrong PIN...").
  static const double pinMessageHeight = 48;

  /// The recovery code screen and dialog.
  static const double recoveryCodeWidth = 400;

  /// Lock screen: the list of names on the left, each name's row (a big
  /// target: 64), and the "Set up the owner" card.
  static const double lockStaffListWidth = 400;
  static const double lockStaffRowHeight = 64;
  static const double setupCardWidth = 440;

  /// The signed-in person's initial in the navigation rail.
  static const double avatar = 36;

  /// Order complete screen ("Order complete + receipt.png"): the summary
  /// column (card and buttons) and the receipt panel on the right.
  static const double completeContentWidth = 440;
  static const double receiptPanelWidth = 440;

  /// The green circle with the check mark, and the check inside it.
  static const double successBadge = 88;
  static const double successIcon = 40;

  /// Small icons inside badges ("Owner mode").
  static const double iconSmall = 16;

  /// Icons inside buttons and inputs.
  static const double icon = 20;

  /// Icons in the navigation rail and the keypad's backspace.
  static const double iconLarge = 24;

  /// Big decorative icons (placeholder pages).
  static const double iconXLarge = 32;

  /// On/off switch.
  static const double switchWidth = 48;
  static const double switchHeight = 28;

  /// Gap between the switch track and its round thumb.
  static const double switchThumbInset = 3;

  /// Thin lines: borders and dividers.
  static const double borderWidth = 1;
}
