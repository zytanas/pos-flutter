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
