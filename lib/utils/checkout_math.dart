/// Money math for checkout. Kept separate from the UI so it can be tested on
/// its own (see test/checkout_math_test.dart).
///
/// All amounts are whole centavos (`int`), like everywhere else in the app.
library;

/// Senior Citizen / PWD discount, in percent. Change it here and the payment
/// dialog's label and math both follow.
///
/// It's a whole-number percent (20, not 0.20) so the math below can stay in
/// whole numbers, with no `double` rounding surprises. If you ever need a
/// fractional rate like 12.5%, switch this to basis points (1250) and divide
/// by 10000 instead of 100.
const int seniorPwdDiscountPercent = 20;

/// The discount on [subtotal], rounded to the nearest centavo (a half
/// centavo rounds up).
///
/// Example: 20% of ₱123.48 (12348) is 2469.6 centavos → 2470 (₱24.70).
///
/// How the rounding works with whole numbers only: `subtotal * percent / 100`
/// is the exact discount. Adding 50 before dividing by 100 makes the result
/// round to nearest instead of always rounding down.
/// (`~/` is integer division: divide and drop the remainder.)
int calculateDiscount(int subtotal, {int percent = seniorPwdDiscountPercent}) {
  return (subtotal * percent + 50) ~/ 100;
}

/// Philippine VAT, in percent. Menu prices of a VAT-registered store
/// include it.
const int vatPercent = 12;

/// [priceWithVat] without the VAT, rounded to the nearest centavo (a half
/// centavo rounds up). This is price ÷ 1.12.
///
/// Example: ₱100.00 (10000) ÷ 1.12 = 8928.57 centavos → 8929 (₱89.29).
///
/// Whole numbers only: price ÷ 1.12 is the same as price × 100 ÷ 112.
/// Adding half of 112 (56) before dividing rounds to the nearest centavo,
/// the same trick as in [calculateDiscount].
int removeVat(int priceWithVat) {
  const divisor = 100 + vatPercent; // 112
  return (priceWithVat * 100 + divisor ~/ 2) ~/ divisor;
}

/// How a Senior Citizen / PWD discount was worked out, in centavos.
///
/// [total] is what comes off the subtotal, and is what the sale saves as
/// its discount amount:
///   customer pays = subtotal − total
class SeniorPwdDiscount {
  /// The VAT removed, because Senior Citizens and PWDs are exempt from VAT
  /// at a VAT-registered store. 0 at a store that isn't VAT-registered.
  final int vatExempt;

  /// The 20% discount itself.
  final int discount;

  const SeniorPwdDiscount({required this.vatExempt, required this.discount});

  int get total => vatExempt + discount;
}

/// The Senior Citizen / PWD discount on [subtotal] (menu prices, which
/// include VAT at a VAT-registered store).
///
/// NOT VAT-registered: a flat 20% off.
///   ₱100.00 → 20% off = ₱20.00 → customer pays ₱80.00
///
/// VAT-registered: the customer is VAT-exempt. Remove the 12% VAT first,
/// then take 20% off the price without VAT.
///   ₱100.00 → without VAT ₱89.29 (VAT ₱10.71)
///           → 20% of ₱89.29 = ₱17.86
///           → customer pays ₱89.29 − ₱17.86 = ₱71.43
///   Total off: ₱10.71 + ₱17.86 = ₱28.57
///
/// Each step is rounded to the nearest centavo, and the parts always add
/// up: subtotal − vatExempt − discount = what the customer pays.
///
/// These rules are what the app does, not legal advice: the owner should
/// confirm them with their accountant (the Settings screen says so).
SeniorPwdDiscount calculateSeniorPwdDiscount(
  int subtotal, {
  required bool vatRegistered,
}) {
  if (!vatRegistered) {
    return SeniorPwdDiscount(
      vatExempt: 0,
      discount: calculateDiscount(subtotal),
    );
  }
  final withoutVat = removeVat(subtotal);
  return SeniorPwdDiscount(
    vatExempt: subtotal - withoutVat,
    discount: calculateDiscount(withoutVat),
  );
}

/// The change to give back, or `null` if [cashReceived] is less than
/// [totalDue] (the customer hasn't paid enough yet).
///
/// Dart note: the return type `int?` means "an int, or null". Returning null
/// for "not enough" forces the code that calls this to handle that case:
/// Dart won't let you use the result as a number until you've checked it.
int? calculateChange({required int totalDue, required int cashReceived}) {
  if (cashReceived < totalDue) {
    return null;
  }
  return cashReceived - totalDue;
}
