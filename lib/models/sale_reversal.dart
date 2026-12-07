import 'package:pos_flutter/models/audit_entry.dart';

/// Where a sale stands. Every sale starts [paid]; a void or refund changes
/// it once, and it never changes back.
enum SaleStatus {
  paid('paid', 'Paid'),
  voided('voided', 'Voided'),
  refunded('refunded', 'Refunded');

  const SaleStatus(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static SaleStatus fromDbValue(String value) {
    return values.firstWhere((status) => status.dbValue == value);
  }
}

/// Void or refund.
///
/// - Void: the sale is cancelled, as if it never happened (e.g. the cashier
///   rang up the wrong order and the customer hasn't left).
/// - Refund: the sale happened, and the money was given back afterwards.
///
/// Both take the sale out of sales totals. For now both are for the whole
/// sale; partial refunds come later.
///
/// Dart note: `void` is a reserved word in Dart, so the choice is called
/// `voidSale`.
enum ReversalType {
  voidSale('void', 'Void', SaleStatus.voided),
  refund('refund', 'Refund', SaleStatus.refunded);

  const ReversalType(this.dbValue, this.label, this.resultingStatus);

  final String dbValue;
  final String label;

  /// The status the sale gets afterwards.
  final SaleStatus resultingStatus;

  static ReversalType fromDbValue(String value) {
    return values.firstWhere((type) => type.dbValue == value);
  }
}

/// Why a sale was voided or refunded, picked from a list.
enum ReversalReason {
  wrongItem('wrong_item', 'Wrong item'),
  customerChangedMind('changed_mind', 'Customer changed mind'),
  duplicateOrder('duplicate_order', 'Duplicate order'),
  paymentIssue('payment_issue', 'Payment issue'),

  /// Needs a typed note explaining what happened.
  other('other', 'Other');

  const ReversalReason(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static ReversalReason fromDbValue(String value) {
    return values.firstWhere((reason) => reason.dbValue == value);
  }
}

/// The record of one void or refund. It is saved as its own row
/// (`sale_reversals`); the original sale is never edited, only its status.
class SaleReversal {
  final int saleId;
  final ReversalType type;
  final ReversalReason reason;

  /// Typed by the owner. Required for [ReversalReason.other], optional
  /// otherwise (null when empty).
  final String? note;

  /// Centavos given back or cancelled: the sale's whole total for now.
  final int amount;
  final AuditActor actor;
  final DateTime createdAt;

  /// The staff member signed in when it was done (the owner approves with
  /// the PIN; this is whoever was at the till). Null for voids and refunds
  /// made before staff profiles existed.
  final String? cashierId;

  /// Their name, joined from the staff table when loaded.
  final String? cashierName;

  const SaleReversal({
    required this.saleId,
    required this.type,
    required this.reason,
    this.note,
    required this.amount,
    required this.actor,
    required this.createdAt,
    this.cashierId,
    this.cashierName,
  });

  /// The reason for display: "Wrong item", or "Other: card reader down".
  String get reasonText {
    final typed = note;
    if (typed == null || typed.isEmpty) return reason.label;
    return reason == ReversalReason.other
        ? 'Other: $typed'
        : '${reason.label}: $typed';
  }

  Map<String, Object?> toMap() {
    return {
      'sale_id': saleId,
      'type': type.dbValue,
      'reason': reason.dbValue,
      'note': note,
      'amount': amount,
      'actor': actor.dbValue,
      'created_at': createdAt.millisecondsSinceEpoch,
      'cashier_id': cashierId,
    };
  }

  factory SaleReversal.fromMap(Map<String, Object?> row) {
    return SaleReversal(
      saleId: row['sale_id'] as int,
      type: ReversalType.fromDbValue(row['type'] as String),
      reason: ReversalReason.fromDbValue(row['reason'] as String),
      note: row['note'] as String?,
      amount: row['amount'] as int,
      actor: AuditActor.fromDbValue(row['actor'] as String),
      createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
      cashierId: row['cashier_id'] as String?,
      cashierName: row['cashier_name'] as String?,
    );
  }
}
