import 'package:pos_flutter/models/cart_item.dart';
import 'package:pos_flutter/models/discount.dart';
import 'package:pos_flutter/models/payment.dart';
import 'package:pos_flutter/models/sale_reversal.dart';
import 'package:pos_flutter/utils/currency.dart';

/// A completed order, saved when the cashier confirms the payment.
///
/// In the database a sale is split over two tables:
///   - `sales`:      one row per order (when, totals, payment, discount)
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

  /// What the customer paid: subtotal minus the discount.
  final int total;
  final List<SaleItem> items;

  /// How it was paid. `null` only for sales saved before payments were
  /// recorded (database version 1).
  final Payment? payment;

  /// The Senior Citizen / PWD discount, or `null` if there was none.
  final Discount? discount;

  /// Paid, voided or refunded. Voided and refunded sales stay in history
  /// but are left out of sales totals.
  final SaleStatus status;

  /// The void or refund record, or null while the sale is [SaleStatus.paid].
  final SaleReversal? reversal;

  /// The staff member signed in when the sale was made. Null for sales made
  /// before staff profiles existed (shown as "—"). Saved as `cashier_id`;
  /// the database service fills it in when the sale is saved.
  final String? cashierId;

  /// Their name, read from the staff table when the sale is loaded. Null
  /// when [cashierId] is.
  final String? cashierName;

  const Sale({
    this.id,
    required this.createdAt,
    required this.subtotal,
    required this.total,
    required this.items,
    this.payment,
    this.discount,
    this.status = SaleStatus.paid,
    this.reversal,
    this.cashierId,
    this.cashierName,
  });

  /// The discount in centavos, 0 when there is none.
  ///
  /// Dart note: `discount?.amount` reads `amount` only if `discount` isn't
  /// null (otherwise the whole thing is null), like JS optional chaining.
  /// `?? 0` then turns null into 0.
  int get discountAmount => discount?.amount ?? 0;

  /// Builds an unsaved sale from the cart, the payment and the optional
  /// discount. The total is worked out here so it always matches.
  ///
  /// Dart note: a `factory` constructor is a constructor that runs code and
  /// returns an object, instead of just assigning fields. You still call it
  /// like a constructor: `Sale.fromCart(cartItems, payment: ...)`.
  factory Sale.fromCart(
    List<CartItem> cartItems, {
    required Payment payment,
    Discount? discount,
  }) {
    final items = cartItems.map(SaleItem.fromCartItem).toList();
    final subtotal = items.fold(0, (sum, item) => sum + item.lineTotal);
    return Sale(
      createdAt: DateTime.now(),
      subtotal: subtotal,
      total: subtotal - (discount?.amount ?? 0),
      items: items,
      payment: payment,
      discount: discount,
    );
  }

  /// A copy of this sale with its database id filled in, used right after
  /// it's saved.
  Sale withId(int id) {
    return Sale(
      id: id,
      createdAt: createdAt,
      subtotal: subtotal,
      total: total,
      items: items,
      payment: payment,
      discount: discount,
      status: status,
      reversal: reversal,
      cashierId: cashierId,
      cashierName: cashierName,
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
      'status': status.dbValue,
      // Dart note: `...` spreads one map into another, like JS `{...a}`.
      // `...?` skips it when the value is null, so a sale without a
      // discount simply leaves those columns out (discount_amount then
      // defaults to 0 in the database).
      ...?payment?.toMap(),
      ...?discount?.toMap(),
      'cashier_id': cashierId,
    };
  }

  /// Builds a Sale from a `sales` row plus its `sale_items` rows, and its
  /// `sale_reversals` row if it was voided or refunded.
  ///
  /// Dart note: database rows come back as `Map<String, Object?>` (like a
  /// JS object whose values could be anything). `as int` tells Dart which
  /// type a value really is. If it is wrong, the app throws an error right
  /// away instead of carrying on with bad data.
  factory Sale.fromMap(
    Map<String, Object?> row,
    List<SaleItem> items, {
    SaleReversal? reversal,
  }) {
    return Sale(
      id: row['id'] as int,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
      subtotal: row['subtotal'] as int,
      total: row['total'] as int,
      items: items,
      payment: Payment.fromMap(row),
      discount: Discount.fromMap(row),
      status: SaleStatus.fromDbValue(row['status'] as String),
      reversal: reversal,
      cashierId: row['cashier_id'] as String?,
      // Joined from the staff table by the query (see getSale).
      cashierName: row['cashier_name'] as String?,
    );
  }
}

/// One line of a saved sale, e.g. "2 × Café Latte (Large) + Oat milk
/// @ ₱195.00".
///
/// The name, size, add-ons and prices are *copied* from the menu at the time
/// of sale. If the owner renames an item or changes its price later, old
/// sales still show what the customer actually paid.
class SaleItem {
  final String menuItemId;
  final String name;

  /// "Large", or null when the item has only one size (and for sales saved
  /// before sizes existed).
  final String? sizeName;

  /// The add-ons on this line, e.g. Oat milk +₱35. Empty if none.
  final List<SaleAddOn> addOns;

  /// Price of ONE, in centavos, at the time of sale: the size's price plus
  /// all its add-ons. (Large ₱160 + Oat milk ₱35 = 19500.)
  final int unitPrice;
  final int quantity;

  const SaleItem({
    required this.menuItemId,
    required this.name,
    required this.unitPrice,
    required this.quantity,
    this.sizeName,
    this.addOns = const [],
  });

  factory SaleItem.fromCartItem(CartItem cartItem) {
    final sizeName = cartItem.size.name;
    return SaleItem(
      menuItemId: cartItem.menuItem.id,
      name: cartItem.menuItem.name,
      // Dart note: `cond ? a : b` works like in JS. An empty size name
      // (one-size items) is saved as null, meaning "no size".
      sizeName: sizeName.isEmpty ? null : sizeName,
      addOns: [
        for (final addOn in cartItem.addOns)
          SaleAddOn(name: addOn.name, price: addOn.price),
      ],
      unitPrice: cartItem.unitPrice,
      quantity: cartItem.quantity,
    );
  }

  /// Size and add-ons for the screen, e.g. "Large · Oat milk +₱35", the
  /// same as CartItem.optionsSummary. Empty when there are none.
  String get optionsSummary {
    return [
      ?sizeName,
      for (final addOn in addOns)
        addOn.price == 0
            ? addOn.name
            : '${addOn.name} +${formatPesoCompact(addOn.price)}',
    ].join(' · ');
  }

  int get lineTotal => unitPrice * quantity;

  /// A row for the `sale_items` table. `saleId` links it to its sale.
  /// The add-ons go into `sale_item_add_ons` (see DatabaseService).
  ///
  /// `line_total` is saved even though it can be calculated, so future
  /// sales reports can simply use SQL `SUM(line_total)`.
  Map<String, Object?> toMap({required int saleId}) {
    return {
      'sale_id': saleId,
      'menu_item_id': menuItemId,
      'name': name,
      'size_name': sizeName,
      'unit_price': unitPrice,
      'quantity': quantity,
      'line_total': lineTotal,
    };
  }

  factory SaleItem.fromMap(
    Map<String, Object?> row, {
    List<SaleAddOn> addOns = const [],
  }) {
    return SaleItem(
      menuItemId: row['menu_item_id'] as String,
      name: row['name'] as String,
      sizeName: row['size_name'] as String?,
      addOns: addOns,
      unitPrice: row['unit_price'] as int,
      quantity: row['quantity'] as int,
    );
  }
}

/// One add-on on a sold line, copied at the time of sale like the item.
class SaleAddOn {
  final String name;

  /// Price of the add-on for ONE item, in centavos.
  final int price;

  const SaleAddOn({required this.name, required this.price});

  /// A row for the `sale_item_add_ons` table, linked to its sale line.
  Map<String, Object?> toMap({required int saleItemId}) {
    return {'sale_item_id': saleItemId, 'name': name, 'price': price};
  }

  factory SaleAddOn.fromMap(Map<String, Object?> row) {
    return SaleAddOn(name: row['name'] as String, price: row['price'] as int);
  }
}
