import 'package:pos_flutter/models/app_settings.dart';
import 'package:pos_flutter/models/discount.dart';
import 'package:pos_flutter/models/payment.dart';
import 'package:pos_flutter/models/sale.dart';

/// Everything printed on a receipt: the store details plus one saved sale.
///
/// It only holds the *content*. How it's laid out (32 characters per line,
/// right-aligned amounts, ...) is decided by `ReceiptFormatter` in
/// lib/services/receipt_formatter.dart, so the same content can be shown on
/// screen now and sent to the printer in phase 4.
class Receipt {
  /// Printed at the bottom. Our receipts are not BIR official receipts.
  ///
  /// Dart note: `static const` belongs to the class, not to each receipt,
  /// so it's written `Receipt.orderSlipNotice`.
  static const String orderSlipNotice =
      'THIS IS AN ORDER SLIP, NOT AN OFFICIAL RECEIPT';

  /// The store details at the top. An empty value prints no line (e.g.
  /// the address when the owner turned it off in Settings → Receipt).
  final String storeName;
  final String storeAddress;
  final String storeContact;
  final String storeTin;

  /// The last line, e.g. "Thank you!" (Settings → Receipt).
  final String footer;

  /// The sale's id in the database.
  final int orderNumber;
  final DateTime dateTime;

  /// Who rang it up, or null for sales from before staff profiles (the
  /// line is then left out).
  final String? cashierName;

  /// The lines of the order. A SaleItem already has everything a receipt
  /// line needs: name, quantity, unit price and line total.
  final List<SaleItem> items;

  /// All amounts in centavos, like everywhere else in the app.
  final int subtotal;
  final int total;

  /// The Senior Citizen / PWD discount (amount, customer name and ID), or
  /// `null` if there was none.
  final Discount? discount;

  /// How it was paid. `null` only for very old sales saved before payments
  /// were recorded; the receipt then simply leaves the payment part out.
  final Payment? payment;

  const Receipt({
    required this.storeName,
    required this.storeAddress,
    required this.storeContact,
    this.storeTin = '',
    required this.footer,
    required this.orderNumber,
    required this.dateTime,
    this.cashierName,
    required this.items,
    required this.subtotal,
    required this.total,
    this.discount,
    this.payment,
  });

  /// Builds the receipt for a sale that has been saved.
  ///
  /// The sale must have its `id` (the order number), so it has to come from
  /// the database or from `sale.withId(...)`. An unsaved sale throws an
  /// error, because a receipt without an order number would be useless.
  ///
  /// The store details and footer come from the owner's [settings]; the
  /// address and contact are left out when they're turned off there.
  factory Receipt.fromSale(Sale sale, {required AppSettings settings}) {
    final orderNumber = sale.id;
    if (orderNumber == null) {
      throw ArgumentError('Only a saved sale (with an id) has a receipt.');
    }

    final store = settings.store;
    final options = settings.receipt;
    return Receipt(
      storeName: store.name,
      storeAddress: options.showAddress ? store.address : '',
      storeContact: options.showContact ? store.contact : '',
      storeTin: store.tin.trim(),
      footer: options.footer,
      orderNumber: orderNumber,
      dateTime: sale.createdAt,
      cashierName: sale.cashierName,
      items: sale.items,
      subtotal: sale.subtotal,
      total: sale.total,
      discount: sale.discount,
      payment: sale.payment,
    );
  }
}
