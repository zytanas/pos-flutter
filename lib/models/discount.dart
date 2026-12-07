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

  /// The amount taken off, in centavos (already rounded).
  /// Use `calculateDiscount()` from utils/checkout_math.dart to work it out.
  final int amount;
  final String customerName;
  final String idNumber;

  const Discount({
    required this.type,
    required this.amount,
    required this.customerName,
    required this.idNumber,
  });

  /// The discount columns of a `sales` row.
  Map<String, Object?> toMap() {
    return {
      'discount_type': type.dbValue,
      'discount_amount': amount,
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
      customerName: row['discount_name'] as String,
      idNumber: row['discount_id_number'] as String,
    );
  }
}
