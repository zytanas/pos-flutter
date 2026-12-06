import 'package:pos_flutter/models/menu_item.dart';

/// One line in the current order: a menu item and how many of it.
class CartItem {
  final MenuItem menuItem;

  /// Not `final`, because the cashier can change it with the − / + buttons.
  int quantity;

  CartItem({required this.menuItem, this.quantity = 1});

  /// Price × quantity, in centavos.
  ///
  /// Dart note: `get` makes this a *getter*, a computed property like a
  /// Vue computed or a JS `get lineTotal() {}`. You read it as
  /// `cartItem.lineTotal`, without parentheses. Because it is calculated each
  /// time, it can never get out of sync with `quantity`.
  /// The `=>` arrow is shorthand for `{ return ...; }`.
  int get lineTotal => menuItem.price * quantity;
}
