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
