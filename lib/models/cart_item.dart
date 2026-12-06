import 'package:pos_flutter/models/menu_item.dart';

/// One line in the current order: a menu item in one size, and how many.
///
/// Two Café Lattes in different sizes are two separate lines.
class CartItem {
  final MenuItem menuItem;

  /// The size the customer chose (for one-size items, their only size).
  final MenuSize size;

  /// Not `final`, because the cashier can change it with the − / + buttons.
  int quantity;

  CartItem({required this.menuItem, required this.size, this.quantity = 1});

  /// The price of one, in centavos.
  int get unitPrice => size.price;

  /// Price × quantity, in centavos.
  ///
  /// Dart note: `get` makes this a *getter*, a computed property like a
  /// Vue computed or a JS `get lineTotal() {}`. You read it as
  /// `cartItem.lineTotal`, without parentheses. Because it is calculated each
  /// time, it can never get out of sync with `quantity`.
  /// The `=>` arrow is shorthand for `{ return ...; }`.
  int get lineTotal => unitPrice * quantity;
}
