/// Which discount was given. Same idea as PaymentMethod: an enhanced enum
/// with the value saved in the database and the label shown on screen.
enum DiscountType {
  seniorCitizen('senior_citizen', 'Senior Citizen', 'Senior'),
  pwd('pwd', 'PWD', 'PWD');

  const DiscountType(this.dbValue, this.label, this.shortLabel);

  final String dbValue;
  final String label;

  /// For tight spaces like the Sales history table: "Senior", "PWD".
  final String shortLabel;

  static DiscountType fromDbValue(String value) {
    return values.firstWhere((type) => type.dbValue == value);
  }
}

/// A Senior Citizen or PWD discount on one sale.
///
/// The customer's name and ID number are saved with the sale because the
/// receipt (phase 4) must show them.
class Discount {
  final DiscountType type;

  /// Everything taken off the subtotal, in centavos (already rounded): the
  /// VAT exemption ([vatExempt]) plus the 20% itself ([percentAmount]).
  /// Use `calculateSeniorPwdDiscount()` from utils/checkout_math.dart to
  /// work it out.
  final int amount;

  /// The part of [amount] that is VAT removed (VAT-registered stores only).
  /// 0 for a flat 20% discount, and for every sale saved before database
  /// version 6.
  ///
  /// Saved with the sale, so a receipt reprinted later shows the same
  /// breakdown even if the owner changes the VAT setting in between.
  final int vatExempt;

  final String customerName;
  final String idNumber;

  const Discount({
    required this.type,
    required this.amount,
    this.vatExempt = 0,
    required this.customerName,
    required this.idNumber,
  });

  /// The 20% part of [amount], without the VAT exemption.
  int get percentAmount => amount - vatExempt;

  /// The discount columns of a `sales` row.
  Map<String, Object?> toMap() {
    return {
      'discount_type': type.dbValue,
      'discount_amount': amount,
      'discount_vat_exempt': vatExempt,
      'discount_name': customerName,
      'discount_id_number': idNumber,
    };
  }

  /// Reads the discount from a `sales` row, or `null` if the sale had none.
  static Discount? fromMap(Map<String, Object?> row) {
    final typeValue = row['discount_type'] as String?;
    if (typeValue == null) {
      return null;
    }
    return Discount(
      type: DiscountType.fromDbValue(typeValue),
      amount: row['discount_amount'] as int,
      // `?? 0`: rows read without this column (it's always there from
      // database version 6) count as having no VAT exemption.
      vatExempt: row['discount_vat_exempt'] as int? ?? 0,
      customerName: row['discount_name'] as String,
      idNumber: row['discount_id_number'] as String,
    );
  }
}
