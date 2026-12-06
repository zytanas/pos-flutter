import 'package:pos_flutter/models/cart_item.dart';

/// A completed order, saved when the cashier presses "Charge".
///
/// In the database a sale is split over two tables:
///   - `sales`:      one row per order (when, subtotal, total)
///   - `sale_items`: one row per line in that order (what, how many, price)
/// They are linked by `sale_items.sale_id`, which holds the `sales.id`.
///
/// All amounts are in centavos, like everywhere else in the app.
class Sale {
  /// The database row id. It is `null` until the sale is saved, because
  /// SQLite picks the number (1, 2, 3, ...) when the row is inserted.
  ///
  /// Dart note: the `?` in `int?` means "an int, or null". Without the `?`,
  /// Dart won't let the value ever be null. (JS lets anything be null.)
  final int? id;
  final DateTime createdAt;
  final int subtotal;

  /// Same as subtotal for now. Discounts (phase 3) will make them differ.
  final int total;
  final List<SaleItem> items;

  const Sale({
    this.id,
    required this.createdAt,
    required this.subtotal,
    required this.total,
    required this.items,
  });

  /// Builds an unsaved sale from the cart.
  ///
  /// Dart note: a `factory` constructor is a constructor that runs code and
  /// returns an object, instead of just assigning fields. You still call it
  /// like a constructor: `Sale.fromCart(cartItems, total: 28000)`.
  factory Sale.fromCart(List<CartItem> cartItems, {required int total}) {
    final items = cartItems.map(SaleItem.fromCartItem).toList();
    final subtotal = items.fold(0, (sum, item) => sum + item.lineTotal);
    return Sale(
      createdAt: DateTime.now(),
      subtotal: subtotal,
      total: total,
      items: items,
    );
  }

  /// Converts this sale into a row for the `sales` table.
  /// Items are saved separately into `sale_items`.
  ///
  /// The time is saved as "milliseconds since 1 Jan 1970 UTC", the same as
  /// JS `Date.now()`. A plain number sorts and compares correctly and has
  /// no time zone confusion.
  Map<String, Object?> toMap() {
    return {
      // Left out while unsaved, so SQLite picks the next number itself.
      if (id != null) 'id': id,
      'created_at': createdAt.millisecondsSinceEpoch,
      'subtotal': subtotal,
      'total': total,
    };
  }

  /// Builds a Sale from a `sales` row plus its `sale_items` rows.
  ///
  /// Dart note: database rows come back as `Map<String, Object?>` (like a
  /// JS object whose values could be anything). `as int` tells Dart which
  /// type a value really is. If it is wrong, the app throws an error right
  /// away instead of carrying on with bad data.
  factory Sale.fromMap(Map<String, Object?> row, List<SaleItem> items) {
    return Sale(
      id: row['id'] as int,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
      subtotal: row['subtotal'] as int,
      total: row['total'] as int,
      items: items,
    );
  }
}

/// One line of a saved sale, e.g. "2 × Café Latte @ ₱140.00".
///
/// The name and price are *copied* from the menu at the time of sale.
/// If the owner renames an item or changes its price later, old sales still
/// show what the customer actually paid.
class SaleItem {
  final String menuItemId;
  final String name;

  /// Price of one, in centavos, at the time of sale.
  final int unitPrice;
  final int quantity;

  const SaleItem({
    required this.menuItemId,
    required this.name,
    required this.unitPrice,
    required this.quantity,
  });

  factory SaleItem.fromCartItem(CartItem cartItem) {
    return SaleItem(
      menuItemId: cartItem.menuItem.id,
      name: cartItem.menuItem.name,
      unitPrice: cartItem.menuItem.price,
      quantity: cartItem.quantity,
    );
  }

  int get lineTotal => unitPrice * quantity;

  /// A row for the `sale_items` table. `saleId` links it to its sale.
  ///
  /// `line_total` is saved even though it can be calculated, so future
  /// sales reports can simply use SQL `SUM(line_total)`.
  Map<String, Object?> toMap({required int saleId}) {
    return {
      'sale_id': saleId,
      'menu_item_id': menuItemId,
      'name': name,
      'unit_price': unitPrice,
      'quantity': quantity,
      'line_total': lineTotal,
    };
  }

  factory SaleItem.fromMap(Map<String, Object?> row) {
    return SaleItem(
      menuItemId: row['menu_item_id'] as String,
      name: row['name'] as String,
      unitPrice: row['unit_price'] as int,
      quantity: row['quantity'] as int,
    );
  }
}
