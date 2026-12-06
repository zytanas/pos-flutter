/// How the customer paid.
///
/// Dart note: an `enum` is a fixed list of choices, like a set of string
/// constants in JS but checked by Dart: a typo like `PaymentMethod.gcsh`
/// won't compile. This is an *enhanced* enum: each choice also carries data
/// (the value saved in the database and the label shown on screen), set
/// through the `const PaymentMethod(...)` constructor below.
///
/// [dbValue] is written out on purpose, instead of using the enum's own name,
/// so renaming a choice in code never breaks sales already saved.
enum PaymentMethod {
  cash('cash', 'Cash'),
  gcash('gcash', 'GCash');

  const PaymentMethod(this.dbValue, this.label);

  final String dbValue;
  final String label;

  /// Finds the choice for a value read from the database.
  /// `values` is the list of all choices, which every enum gets for free.
  static PaymentMethod fromDbValue(String value) {
    return values.firstWhere((method) => method.dbValue == value);
  }
}

/// The payment for one sale.
///
/// GCash is recorded by hand: the cashier checks the customer's GCash
/// confirmation on their phone and may type in its reference number. There
/// is no connection to GCash itself.
class Payment {
  final PaymentMethod method;

  /// Cash handed over by the customer, in centavos. `null` for GCash.
  final int? cashReceived;

  /// Change given back, in centavos. Always 0 for GCash.
  final int changeAmount;

  /// The GCash reference number, if the cashier entered one.
  final String? gcashReference;

  /// Dart note: these are *named constructors*. A class can have several,
  /// each with its own name, so you write `Payment.cash(...)` or
  /// `Payment.gcash(...)`. It makes it impossible to create a cash payment
  /// with a GCash reference, or a GCash payment with change.
  ///
  /// The part after `:` (the initializer list) sets the fields that the
  /// caller doesn't pass in.
  /// `required int this.cashReceived` takes a non-null int, even though the
  /// field itself allows null (for GCash).
  const Payment.cash({
    required int this.cashReceived,
    required this.changeAmount,
  }) : method = PaymentMethod.cash,
       gcashReference = null;

  const Payment.gcash({this.gcashReference})
    : method = PaymentMethod.gcash,
      cashReceived = null,
      changeAmount = 0;

  /// The payment columns of a `sales` row.
  Map<String, Object?> toMap() {
    return {
      'payment_method': method.dbValue,
      'cash_received': cashReceived,
      'change_amount': changeAmount,
      'gcash_reference': gcashReference,
    };
  }

  /// Reads the payment from a `sales` row. Returns `null` for sales saved
  /// before payments were recorded (database version 1), because we don't
  /// know how those were paid.
  static Payment? fromMap(Map<String, Object?> row) {
    final methodValue = row['payment_method'] as String?;
    if (methodValue == null) {
      return null;
    }

    // Dart note: this is a *switch expression*. Like a JS switch, but it
    // gives back a value, and each case is written `pattern => result`.
    // Dart checks that every PaymentMethod is handled: if we add a third
    // method later, this line won't compile until we handle it here too.
    return switch (PaymentMethod.fromDbValue(methodValue)) {
      PaymentMethod.cash => Payment.cash(
        cashReceived: row['cash_received'] as int,
        changeAmount: row['change_amount'] as int,
      ),
      PaymentMethod.gcash => Payment.gcash(
        gcashReference: row['gcash_reference'] as String?,
      ),
    };
  }
}
