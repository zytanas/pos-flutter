import 'package:pos_flutter/models/add_on.dart';
import 'package:pos_flutter/models/menu_item.dart';
import 'package:pos_flutter/utils/currency.dart';

/// One line in the current order: a menu item in one size, with its
/// add-ons, and how many.
///
/// Two Café Lattes are one line (×2) only if size and add-ons are the same;
/// a Large with oat milk and a plain Regular are two lines.
class CartItem {
  final MenuItem menuItem;

  /// The size the customer chose (for one-size items, their only size).
  final MenuSize size;

  /// The add-ons the customer chose, in the menu's order. Empty if none.
  final List<AddOn> addOns;

  /// Not `final`, because the cashier can change it with the − / + buttons.
  int quantity;

  CartItem({
    required this.menuItem,
    required this.size,
    this.addOns = const [],
    this.quantity = 1,
  });

  /// The price of ONE, in centavos: the size's price plus every add-on.
  ///
  /// Dart note: `.fold()` is like JS `.reduce()` with a starting value.
  int get unitPrice =>
      addOns.fold(size.price, (sum, addOn) => sum + addOn.price);

  /// Price × quantity, in centavos.
  ///
  /// Dart note: `get` makes this a *getter*, a computed property like a
  /// Vue computed or a JS `get lineTotal() {}`. You read it as
  /// `cartItem.lineTotal`, without parentheses. Because it is calculated each
  /// time, it can never get out of sync with `quantity`.
  /// The `=>` arrow is shorthand for `{ return ...; }`.
  int get lineTotal => unitPrice * quantity;

  /// What was chosen, for the cart and payment dialog: "Large · Oat milk
  /// +₱35 · Warmed". Empty for a one-size item without add-ons.
  String get optionsSummary {
    return [
      if (size.name.isNotEmpty) size.name,
      for (final addOn in addOns)
        addOn.price == 0
            ? addOn.name
            : '${addOn.name} +${formatPesoCompact(addOn.price)}',
    ].join(' · ');
  }

  /// Whether this line is [item] in [size] with exactly [addOns], so adding
  /// the same choice again just raises the quantity.
  bool hasSameChoice(MenuItem item, MenuSize size, List<AddOn> addOns) {
    if (menuItem.id != item.id || this.size.name != size.name) return false;
    // Dart note: `{...}` with single values makes a Set; two Sets are
    // compared item by item with `containsAll` plus the length.
    final mine = {for (final addOn in this.addOns) addOn.id};
    final theirs = {for (final addOn in addOns) addOn.id};
    return mine.length == theirs.length && mine.containsAll(theirs);
  }
}
