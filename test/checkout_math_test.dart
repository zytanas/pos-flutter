import 'package:flutter_test/flutter_test.dart';

import 'package:pos_flutter/utils/checkout_math.dart';
import 'package:pos_flutter/utils/currency.dart';

void main() {
  group('calculateDiscount', () {
    test('is 20% by default', () {
      expect(seniorPwdDiscountPercent, 20);
      expect(calculateDiscount(34500), 6900); // ₱345.00 → ₱69.00 off
      expect(calculateDiscount(10000), 2000);
      expect(calculateDiscount(0), 0);
    });

    test('rounds to the nearest centavo', () {
      expect(calculateDiscount(12345), 2469); // 2469.0
      expect(calculateDiscount(12347), 2469); // 2469.4 → down
      expect(calculateDiscount(12348), 2470); // 2469.6 → up
      expect(calculateDiscount(1), 0); // 0.2 → down
      expect(calculateDiscount(3), 1); // 0.6 → up
    });

    test('rounds an exact half centavo up', () {
      // 20% never lands on exactly half a centavo, so use 5% to check it.
      expect(calculateDiscount(10, percent: 5), 1); // 0.5 → 1
      expect(calculateDiscount(30, percent: 5), 2); // 1.5 → 2
      expect(calculateDiscount(50, percent: 5), 3); // 2.5 → 3
    });

    test('subtotal minus discount gives the total due', () {
      const subtotal = 12348;
      final total = subtotal - calculateDiscount(subtotal);
      expect(total, 9878); // ₱123.48 − ₱24.70 = ₱98.78
    });

    test('stays exact for large orders', () {
      expect(calculateDiscount(999999999), 200000000); // 199999999.8 → up
    });
  });

  group('removeVat (price ÷ 1.12)', () {
    test('worked examples', () {
      expect(vatPercent, 12);
      expect(removeVat(11200), 10000); // ₱112.00 → ₱100.00 exactly
      expect(removeVat(5600), 5000); // ₱56.00 → ₱50.00 exactly
      expect(removeVat(10000), 8929); // ₱100.00 → 8928.57 → ₱89.29
      expect(removeVat(34500), 30804); // ₱345.00 → 30803.57 → ₱308.04
      expect(removeVat(0), 0);
    });

    test('rounds to the nearest centavo; exactly half rounds up', () {
      expect(removeVat(14), 13); // 12.5 → 13
      expect(removeVat(13), 12); // 11.607 → 12
      expect(removeVat(1), 1); // 0.893 → 1
      expect(removeVat(10001), 8929); // 8929.46 → down
    });
  });

  group('calculateSeniorPwdDiscount', () {
    test('not VAT-registered: a flat 20%, same as before', () {
      // ₱100.00 → ₱20.00 off → customer pays ₱80.00
      final result = calculateSeniorPwdDiscount(10000, vatRegistered: false);
      expect(result.vatExempt, 0);
      expect(result.discount, 2000);
      expect(result.total, 2000);

      // Every amount gives exactly the old calculateDiscount result.
      for (var subtotal = 0; subtotal <= 20000; subtotal += 37) {
        expect(
          calculateSeniorPwdDiscount(subtotal, vatRegistered: false).total,
          calculateDiscount(subtotal),
        );
      }
    });

    test('VAT-registered, ₱100.00: VAT out first, then 20% off', () {
      // ₱100.00 ÷ 1.12 = ₱89.29        (VAT removed: ₱10.71)
      // 20% of ₱89.29 = 17.858 → ₱17.86
      // Customer pays ₱89.29 − ₱17.86 = ₱71.43 (₱28.57 off in all)
      final result = calculateSeniorPwdDiscount(10000, vatRegistered: true);
      expect(result.vatExempt, 1071);
      expect(result.discount, 1786);
      expect(result.total, 2857);
      expect(10000 - result.total, 7143);
    });

    test('VAT-registered, ₱56.00: round numbers', () {
      // ₱56.00 ÷ 1.12 = ₱50.00 (VAT ₱6.00); 20% of ₱50.00 = ₱10.00;
      // customer pays ₱40.00.
      final result = calculateSeniorPwdDiscount(5600, vatRegistered: true);
      expect(result.vatExempt, 600);
      expect(result.discount, 1000);
      expect(5600 - result.total, 4000);
    });

    test('VAT-registered, ₱345.00: both steps round', () {
      // ₱345.00 ÷ 1.12 = 30803.57 → ₱308.04 (VAT ₱36.96)
      // 20% of ₱308.04 = 6160.8 → ₱61.61
      // Customer pays ₱308.04 − ₱61.61 = ₱246.43
      final result = calculateSeniorPwdDiscount(34500, vatRegistered: true);
      expect(result.vatExempt, 3696);
      expect(result.discount, 6161);
      expect(34500 - result.total, 24643);
    });

    test('the parts always add up and are never negative', () {
      for (var subtotal = 0; subtotal <= 30000; subtotal++) {
        final result = calculateSeniorPwdDiscount(
          subtotal,
          vatRegistered: true,
        );
        final withoutVat = removeVat(subtotal);
        expect(result.vatExempt, subtotal - withoutVat);
        expect(result.discount, calculateDiscount(withoutVat));
        expect(result.vatExempt, greaterThanOrEqualTo(0));
        expect(subtotal - result.total, withoutVat - result.discount);
        expect(subtotal - result.total, greaterThanOrEqualTo(0));
      }
    });

    test('a zero order has no discount', () {
      final result = calculateSeniorPwdDiscount(0, vatRegistered: true);
      expect(result.total, 0);
    });

    test('stays exact for large orders', () {
      // ₱9,999,999.99 ÷ 1.12 = 892857141.96 → 892857142
      // 20% of that = 178571428.4 → 178571428
      final result = calculateSeniorPwdDiscount(999999999, vatRegistered: true);
      expect(result.vatExempt, 999999999 - 892857142);
      expect(result.discount, 178571428);
    });
  });

  group('calculateChange', () {
    test('gives the difference when enough cash is received', () {
      expect(calculateChange(totalDue: 34500, cashReceived: 50000), 15500);
      expect(calculateChange(totalDue: 27600, cashReceived: 100000), 72400);
    });

    test('is zero for the exact amount', () {
      expect(calculateChange(totalDue: 34500, cashReceived: 34500), 0);
      expect(calculateChange(totalDue: 0, cashReceived: 0), 0);
    });

    test('is null when the cash is less than the total', () {
      expect(calculateChange(totalDue: 34500, cashReceived: 34499), isNull);
      expect(calculateChange(totalDue: 34500, cashReceived: 0), isNull);
    });
  });

  group('parsePesoInput', () {
    test('reads pesos and centavos without rounding errors', () {
      expect(parsePesoInput('500'), 50000);
      expect(parsePesoInput('345.5'), 34550);
      expect(parsePesoInput('345.05'), 34505);
      expect(parsePesoInput('0.29'), 29);
      expect(parsePesoInput('500.'), 50000);
      expect(parsePesoInput('.5'), 50);
      expect(parsePesoInput(' 100 '), 10000);
    });

    test('returns null for text that is not an amount', () {
      expect(parsePesoInput(''), isNull);
      expect(parsePesoInput('.'), isNull);
      expect(parsePesoInput('abc'), isNull);
      expect(parsePesoInput('1.234'), isNull);
      expect(parsePesoInput('1,000'), isNull);
      expect(parsePesoInput('-5'), isNull);
    });

    test('centavosToInput goes the other way', () {
      expect(centavosToInput(34550), '345.50');
      expect(centavosToInput(50000), '500.00');
      expect(centavosToInput(5), '0.05');
      expect(parsePesoInput(centavosToInput(27605)), 27605);
    });
  });
}
