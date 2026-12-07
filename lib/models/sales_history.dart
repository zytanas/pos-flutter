import 'package:pos_flutter/models/discount.dart';
import 'package:pos_flutter/models/payment.dart';
import 'package:pos_flutter/models/sale_reversal.dart';
import 'package:pos_flutter/utils/date_range.dart';

/// What the Sales history list is showing: a date range, optionally one
/// payment method, and optionally a search text.
class SalesFilter {
  final DateRange range;

  /// Only sales paid this way, or null for all payments.
  final PaymentMethod? paymentMethod;

  /// An order number ("24", "#0024") or part of a Senior/PWD customer's
  /// name. Empty for no search.
  final String search;

  const SalesFilter({
    required this.range,
    this.paymentMethod,
    this.search = '',
  });
}

/// One row of the Sales history table: just what the table shows, so a
/// month of sales loads quickly. Tapping a row loads the full Sale.
class SaleListEntry {
  final int id;
  final DateTime createdAt;

  /// Number of items, counting quantities: 2× Latte + 1× Ensaymada = 3.
  final int itemCount;

  /// Null only for sales saved before payments were recorded (version 1).
  final PaymentMethod? paymentMethod;
  final DiscountType? discountType;

  /// Centavos, after the discount.
  final int total;
  final SaleStatus status;

  const SaleListEntry({
    required this.id,
    required this.createdAt,
    required this.itemCount,
    required this.paymentMethod,
    required this.discountType,
    required this.total,
    required this.status,
  });

  factory SaleListEntry.fromMap(Map<String, Object?> row) {
    final method = row['payment_method'] as String?;
    final discount = row['discount_type'] as String?;
    return SaleListEntry(
      id: row['id'] as int,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
      itemCount: row['item_count'] as int,
      // Dart note: `x == null ? null : f(x)` converts only when there is a
      // value. (Dart can't call `fromDbValue` on null.)
      paymentMethod: method == null ? null : PaymentMethod.fromDbValue(method),
      discountType: discount == null
          ? null
          : DiscountType.fromDbValue(discount),
      total: row['total'] as int,
      status: SaleStatus.fromDbValue(row['status'] as String),
    );
  }
}

/// The numbers in the line under "Sales history":
/// "Today · 24 orders · ₱6,284.50 · 1 voided · 1 refunded".
///
/// Voided and refunded sales are NOT in [paidCount] or [paidTotal]: they
/// didn't bring in money. They are only counted on their own.
class SalesSummary {
  final int paidCount;

  /// Centavos.
  final int paidTotal;
  final int voidedCount;
  final int refundedCount;

  const SalesSummary({
    required this.paidCount,
    required this.paidTotal,
    required this.voidedCount,
    required this.refundedCount,
  });

  static const SalesSummary empty = SalesSummary(
    paidCount: 0,
    paidTotal: 0,
    voidedCount: 0,
    refundedCount: 0,
  );
}
