import 'package:flutter_test/flutter_test.dart';

import 'package:pos_flutter/models/app_settings.dart';
import 'package:pos_flutter/models/discount.dart';
import 'package:pos_flutter/models/payment.dart';
import 'package:pos_flutter/models/receipt.dart';
import 'package:pos_flutter/models/sale.dart';
import 'package:pos_flutter/models/store_info.dart';
import 'package:pos_flutter/services/receipt_formatter.dart';
import 'package:pos_flutter/utils/currency.dart';

// Test data. Fixed values (not the defaults in store_settings.dart), so
// changing the real store details never breaks these tests.

const store = StoreInfo(
  name: 'Kape Kanto',
  address: '12 Rizal St., Brgy. Malinis, Quezon City',
  contact: '0917 123 4567',
);

const settings = AppSettings(
  store: store,
  receipt: ReceiptSettings(footer: 'Thank you!'),
);

const formatter = ReceiptFormatter();

SaleItem item(String name, int unitPrice, int quantity) => SaleItem(
  menuItemId: name.toLowerCase(),
  name: name,
  unitPrice: unitPrice,
  quantity: quantity,
);

/// A saved sale (with an order number) built from [items], with the totals
/// worked out the same way the app does it.
Sale saleOf(
  List<SaleItem> items, {
  required Payment payment,
  Discount? discount,
  int id = 12,
}) {
  final subtotal = items.fold(0, (sum, item) => sum + item.lineTotal);
  return Sale(
    id: id,
    createdAt: DateTime(2026, 12, 6, 14, 35), // Dec 6, 2026, 2:35 PM
    subtotal: subtotal,
    total: subtotal - (discount?.amount ?? 0),
    items: items,
    payment: payment,
    discount: discount,
  );
}

List<String> format(Sale sale) =>
    formatter.formatLines(Receipt.fromSale(sale, settings: settings));

/// Checks the 32-column rule on every line.
void expectFitsPaper(List<String> lines) {
  for (final line in lines) {
    expect(
      line.length,
      lessThanOrEqualTo(32),
      reason: 'Line is too wide for 58mm paper: "$line"',
    );
  }
}

void main() {
  group('Full receipt layout', () {
    test('cash payment, no discount', () {
      final lines = format(
        saleOf(
          [item('Café Latte', 14000, 2), item('Ensaymada', 6500, 1)],
          payment: const Payment.cash(cashReceived: 50000, changeAmount: 15500),
        ),
      );

      // Right-aligned lines are exactly 32 characters, so in a monospace
      // editor their last characters line up, like on the paper.
      expect(lines, [
        '           Kape Kanto',
        '  12 Rizal St., Brgy. Malinis,',
        '          Quezon City',
        '         0917 123 4567',
        '',
        '           ORDER SLIP',
        '--------------------------------',
        'Order No.                     12',
        'Date       Dec 06, 2026 02:35 PM',
        '--------------------------------',
        'Café Latte',
        '  2 x 140.00              280.00',
        'Ensaymada',
        '  1 x 65.00                65.00',
        '--------------------------------',
        'Subtotal                  345.00',
        '================================',
        'TOTAL                     345.00',
        '================================',
        'Payment                     Cash',
        'Cash received             500.00',
        'Change                    155.00',
        '--------------------------------',
        ' THIS IS AN ORDER SLIP, NOT AN',
        '        OFFICIAL RECEIPT',
        '',
        '           Thank you!',
      ]);
      expectFitsPaper(lines);
    });

    test('VAT-exempt Senior Citizen discount: VAT line, then the 20%', () {
      // ₱345.00 at a VAT-registered store (see checkout_math_test.dart):
      // VAT ₱36.96, 20% ₱61.61, ₱98.57 off in all, customer pays ₱246.43.
      final lines = format(
        saleOf(
          [item('Café Latte', 14000, 2), item('Ensaymada', 6500, 1)],
          payment: const Payment.gcash(),
          discount: const Discount(
            type: DiscountType.seniorCitizen,
            amount: 9857,
            vatExempt: 3696,
            customerName: 'Lola Remedios',
            idNumber: 'SC-12345',
          ),
        ),
      );

      final fromSubtotal = lines.sublist(
        lines.indexOf('Subtotal                  345.00'),
      );
      expect(fromSubtotal.take(7), [
        'Subtotal                  345.00',
        'Less VAT 12%              -36.96',
        'Senior Citizen Disc.      -61.61',
        '  Name: Lola Remedios',
        '  ID No.: SC-12345',
        '================================',
        'TOTAL                     246.43',
      ]);
      expectFitsPaper(lines);
    });

    test('Senior Citizen discount with GCash', () {
      final lines = format(
        saleOf(
          [item('Café Latte', 14000, 2), item('Ensaymada', 6500, 1)],
          payment: const Payment.gcash(gcashReference: '1029384756'),
          discount: const Discount(
            type: DiscountType.seniorCitizen,
            amount: 6900,
            customerName: 'Lola Remedios',
            idNumber: 'SC-12345',
          ),
        ),
      );

      // Only the part from the subtotal down changes.
      final fromSubtotal = lines.sublist(
        lines.indexOf('Subtotal                  345.00'),
      );
      expect(fromSubtotal, [
        'Subtotal                  345.00',
        'Senior Citizen Disc.      -69.00',
        '  Name: Lola Remedios',
        '  ID No.: SC-12345',
        '================================',
        'TOTAL                     276.00',
        '================================',
        'Payment                    GCash',
        'GCash Ref. No.        1029384756',
        '--------------------------------',
        ' THIS IS AN ORDER SLIP, NOT AN',
        '        OFFICIAL RECEIPT',
        '',
        '           Thank you!',
      ]);
      expectFitsPaper(lines);
    });
  });

  group('Discount', () {
    test('PWD discount shows its label, name and ID', () {
      final lines = format(
        saleOf(
          [item('Americano', 12000, 1)],
          payment: const Payment.cash(cashReceived: 10000, changeAmount: 400),
          discount: const Discount(
            type: DiscountType.pwd,
            amount: 2400,
            customerName: 'Juan dela Cruz',
            idNumber: 'PWD-0001',
          ),
        ),
      );
      expect(lines, contains('PWD Disc.                 -24.00'));
      expect(lines, contains('  Name: Juan dela Cruz'));
      expect(lines, contains('  ID No.: PWD-0001'));
      expect(lines, contains('TOTAL                      96.00'));
      expectFitsPaper(lines);
    });

    test('no discount lines without a discount', () {
      final lines = format(
        saleOf([
          item('Americano', 12000, 1),
        ], payment: const Payment.cash(cashReceived: 12000, changeAmount: 0)),
      );
      expect(lines.where((line) => line.contains('Disc.')), isEmpty);
      expect(lines.where((line) => line.contains('Name:')), isEmpty);
      expect(lines.where((line) => line.contains('ID No.:')), isEmpty);
    });

    test('a long customer name wraps and stays indented', () {
      final lines = format(
        saleOf(
          [item('Americano', 12000, 1)],
          payment: const Payment.gcash(),
          discount: const Discount(
            type: DiscountType.seniorCitizen,
            amount: 2400,
            customerName: 'Maria Concepcion Bartolome-Villanueva',
            idNumber: 'SC-2026-000123456',
          ),
        ),
      );
      expect(
        lines,
        containsAllInOrder([
          '  Name: Maria Concepcion',
          '  Bartolome-Villanueva',
          '  ID No.: SC-2026-000123456',
        ]),
      );
      expectFitsPaper(lines);
    });
  });

  group('Sizes and add-ons', () {
    test('size after the name, one line per add-on, no add-on amounts', () {
      final lines = format(
        saleOf(
          [
            const SaleItem(
              menuItemId: 'cof-latte',
              name: 'Café Latte',
              sizeName: 'Large',
              addOns: [
                SaleAddOn(name: 'Oat milk', price: 3500),
                SaleAddOn(name: 'Extra shot', price: 4000),
              ],
              unitPrice: 23500,
              quantity: 2,
            ),
            item('Ensaymada', 6500, 1),
          ],
          payment: const Payment.cash(cashReceived: 60000, changeAmount: 6500),
        ),
      );

      // The price of one (₱235) already includes the add-ons.
      final start = lines.indexOf('Café Latte (Large)');
      expect(lines.sublist(start, start + 6), [
        'Café Latte (Large)',
        '  + Oat milk',
        '  + Extra shot',
        '  2 x 235.00              470.00',
        'Ensaymada',
        '  1 x 65.00                65.00',
      ]);
      expectFitsPaper(lines);
    });

    test('a long name with its size wraps; a long add-on stays indented', () {
      final lines = format(
        saleOf([
          const SaleItem(
            menuItemId: 'x',
            name: 'Caramel Macchiato Frappuccino',
            sizeName: 'Large',
            addOns: [
              SaleAddOn(
                name: 'Extra caramel drizzle and whipped cream',
                price: 3000,
              ),
            ],
            unitPrice: 21500,
            quantity: 1,
          ),
        ], payment: const Payment.gcash()),
      );

      expect(lines, contains('Caramel Macchiato Frappuccino'));
      expect(lines, contains('(Large)'));
      expect(lines, contains('  + Extra caramel drizzle and'));
      expect(lines, contains('  whipped cream'));
      expectFitsPaper(lines);
    });
  });

  group('Long item names', () {
    test('wrap between words, then show qty × price and total', () {
      final lines = format(
        saleOf([
          item('Iced Caramel Macchiato with Extra Shot and Oat Milk', 19500, 1),
        ], payment: const Payment.gcash()),
      );
      expect(
        lines,
        containsAllInOrder([
          'Iced Caramel Macchiato with',
          'Extra Shot and Oat Milk',
          '  1 x 195.00              195.00',
        ]),
      );
      expectFitsPaper(lines);
    });

    test('a single word longer than the line is cut into pieces', () {
      final lines = format(
        saleOf([
          item('Supercalifragilisticexpialidocious-Frappe', 15000, 1),
        ], payment: const Payment.gcash()),
      );
      expect(
        lines,
        containsAllInOrder([
          'Supercalifragilisticexpialidocio',
          'us-Frappe',
          '  1 x 150.00              150.00',
        ]),
      );
      expectFitsPaper(lines);
    });

    test('a name of exactly 32 characters stays on one line', () {
      const name = 'Ube Cheese Pandesal Box of Six 6'; // 32 characters
      expect(name.length, 32);
      final lines = format(
        saleOf([item(name, 30000, 1)], payment: const Payment.gcash()),
      );
      expect(
        lines,
        containsAllInOrder([name, '  1 x 300.00              300.00']),
      );
    });
  });

  group('Big amounts', () {
    test('thousands separators, still right-aligned', () {
      final lines = format(
        saleOf(
          [item('Party Tray', 123450, 12)], // 12 × ₱1,234.50 = ₱14,814.00
          payment: const Payment.cash(
            cashReceived: 1500000,
            changeAmount: 18600,
          ),
        ),
      );
      expect(lines, contains('  12 x 1,234.50        14,814.00'));
      expect(lines, contains('Subtotal               14,814.00'));
      expect(lines, contains('TOTAL                  14,814.00'));
      expect(lines, contains('Cash received          15,000.00'));
      expect(lines, contains('Change                    186.00'));
      expectFitsPaper(lines);
    });

    test('when qty × price and total do not fit, the total moves to the '
        'next line instead of being cut off', () {
      // 99 × ₱9,999,999.00 = ₱989,999,901.00
      final lines = format(
        saleOf([
          item('Catering Package', 999999900, 99),
        ], payment: const Payment.gcash()),
      );
      expect(
        lines,
        containsAllInOrder([
          'Catering Package',
          '  99 x 9,999,999.00',
          '                  989,999,901.00',
        ]),
      );
      expect(lines, contains('TOTAL             989,999,901.00'));
      expectFitsPaper(lines);
    });

    test('amounts on the right always end at column 32', () {
      final lines = format(
        saleOf(
          [
            item('Café Latte', 14000, 2),
            item('Party Tray', 123450, 12),
            item('Catering Package', 999999900, 99),
          ],
          payment: const Payment.cash(
            cashReceived: 100000000000,
            changeAmount: 10000000000,
          ),
        ),
      );
      // Every line ending in an amount like "1,234.50" is right-aligned,
      // except a "qty x price" line whose total moved to the next line.
      final qtyTimesPriceOnly = RegExp(r'^  \d+ x [\d,]+\.\d\d$');
      final amountLines = lines.where(
        (line) =>
            RegExp(r'\d\.\d\d$').hasMatch(line) &&
            !qtyTimesPriceOnly.hasMatch(line),
      );
      expect(amountLines, isNotEmpty);
      for (final line in amountLines) {
        expect(line.length, 32, reason: '"$line" is not right-aligned');
      }
      expectFitsPaper(lines);
    });
  });

  group('Payment', () {
    test('GCash without a reference number has no Ref. line', () {
      final lines = format(
        saleOf([item('Americano', 12000, 1)], payment: const Payment.gcash()),
      );
      expect(lines, contains('Payment                    GCash'));
      expect(lines.where((line) => line.contains('Ref.')), isEmpty);
    });

    test('a very long GCash reference wraps, right-aligned', () {
      final lines = format(
        saleOf([
          item('Americano', 12000, 1),
        ], payment: const Payment.gcash(gcashReference: '1234567890123456789')),
      );
      expect(
        lines,
        containsAllInOrder([
          'GCash Ref. No.',
          '             1234567890123456789',
        ]),
      );
      expectFitsPaper(lines);
    });

    test('old sales without payment info leave the payment part out', () {
      final sale = Sale(
        id: 1,
        createdAt: DateTime(2026, 1, 2, 9, 5),
        subtotal: 12000,
        total: 12000,
        items: [item('Americano', 12000, 1)],
      );
      final lines = format(sale);
      expect(lines.where((line) => line.startsWith('Payment')), isEmpty);
      expect(lines, contains('TOTAL                     120.00'));
      expectFitsPaper(lines);
    });
  });

  group('Receipt.fromSale', () {
    test('needs a saved sale (with an order number)', () {
      final unsaved = Sale.fromCart(const [], payment: const Payment.gcash());
      expect(
        () => Receipt.fromSale(unsaved, settings: settings),
        throwsArgumentError,
      );
    });

    test('the cashier prints under the date; old sales without one have no '
        'line', () {
      final sale = saleOf([
        item('Latte', 15000, 1),
      ], payment: const Payment.gcash());
      final withCashier = Sale(
        id: sale.id,
        createdAt: sale.createdAt,
        subtotal: sale.subtotal,
        total: sale.total,
        items: sale.items,
        payment: sale.payment,
        cashierId: 'staff-1',
        cashierName: 'Ana',
      );
      final lines = format(withCashier);
      final date = lines.indexWhere((l) => l.startsWith('Date'));
      expect(lines[date + 1], 'Cashier                      Ana');
      expectFitsPaper(lines);

      expect(format(sale).any((l) => l.startsWith('Cashier')), isFalse);
    });

    test('a blank store contact prints no line', () {
      const noContact = AppSettings(
        store: StoreInfo(
          name: 'Kape Kanto',
          address: 'Quezon City',
          contact: '',
        ),
        receipt: ReceiptSettings(footer: 'Salamat po!'),
      );
      final lines = formatter.formatLines(
        Receipt.fromSale(
          saleOf([item('Americano', 12000, 1)], payment: const Payment.gcash()),
          settings: noContact,
        ),
      );
      expect(lines.take(3), [
        '           Kape Kanto',
        '          Quezon City',
        '',
      ]);
      expect(lines.last, '          Salamat po!');
    });
  });

  group('Store details from Settings', () {
    final sale = saleOf([
      item('Americano', 12000, 1),
    ], payment: const Payment.gcash());

    test('a TIN prints centered under the contact number', () {
      final withTin = settings.copyWith(
        store: store.copyWith(tin: '123-456-789-000'),
      );
      final lines = formatter.formatLines(
        Receipt.fromSale(sale, settings: withTin),
      );
      expect(lines.take(6), [
        '           Kape Kanto',
        '  12 Rizal St., Brgy. Malinis,',
        '          Quezon City',
        '         0917 123 4567',
        '      TIN 123-456-789-000',
        '',
      ]);
    });

    test('hidden address and contact are left out; the name stays', () {
      final hidden = settings.copyWith(
        receipt: settings.receipt.copyWith(
          showAddress: false,
          showContact: false,
        ),
      );
      final lines = formatter.formatLines(
        Receipt.fromSale(sale, settings: hidden),
      );
      expect(lines.take(3), [
        '           Kape Kanto',
        '',
        '           ORDER SLIP',
      ]);
    });

    test('the order slip notice always prints, whatever the settings', () {
      // Everything that can be turned off or emptied, on both widths.
      for (final width in PaperWidth.values) {
        final bare = settings.copyWith(
          store: store.copyWith(address: '', contact: '', tin: ''),
          receipt: ReceiptSettings(
            footer: '',
            showAddress: false,
            showContact: false,
            paperWidth: width,
          ),
        );
        final text = formatReceipt(sale, bare);
        expect(
          text.replaceAll(RegExp(r'\s+'), ' '),
          contains(Receipt.orderSlipNotice),
        );
      }
    });

    test('the footer message is the last line', () {
      final custom = settings.copyWith(
        receipt: settings.receipt.copyWith(footer: 'Salamat po! Balik kayo.'),
      );
      final lines = formatter.formatLines(
        Receipt.fromSale(sale, settings: custom),
      );
      expect(lines.last, '    Salamat po! Balik kayo.');
    });

    test('formatReceipt uses the paper width from the settings', () {
      final narrow = formatReceipt(sale, settings).split('\n');
      final wide = formatReceipt(
        sale,
        settings.copyWith(
          receipt: settings.receipt.copyWith(paperWidth: PaperWidth.mm80),
        ),
      ).split('\n');

      expect(narrow, contains('-' * 32));
      expect(wide, contains('-' * 48));
      expect(wide.every((line) => line.length <= 48), isTrue);
    });
  });

  group('Other paper widths', () {
    test('an 80mm (48-column) formatter uses the wider width', () {
      const wide = ReceiptFormatter(width: 48);
      final lines = wide.formatLines(
        Receipt.fromSale(
          saleOf([item('Americano', 12000, 1)], payment: const Payment.gcash()),
          settings: settings,
        ),
      );
      expect(lines, contains('-' * 48));
      expect(lines, contains('TOTAL${' ' * 37}120.00'));
      for (final line in lines) {
        expect(line.length, lessThanOrEqualTo(48));
      }
    });
  });

  group('wrapText', () {
    test('breaks between words', () {
      expect(wrapText('one two three four', 9), ['one two', 'three', 'four']);
    });

    test('collapses extra spaces', () {
      expect(wrapText('  one   two  ', 32), ['one two']);
    });

    test('cuts words longer than a line', () {
      expect(wrapText('abcdefghij xy', 4), ['abcd', 'efgh', 'ij', 'xy']);
      expect(wrapText('abcdefgh', 4), ['abcd', 'efgh']);
    });

    test('empty text gives no lines', () {
      expect(wrapText('', 32), isEmpty);
      expect(wrapText('   ', 32), isEmpty);
    });
  });

  group('formatReceiptDateTime', () {
    test('uses a 12-hour clock', () {
      expect(
        formatReceiptDateTime(DateTime(2026, 12, 6, 14, 35)),
        'Dec 06, 2026 02:35 PM',
      );
      expect(
        formatReceiptDateTime(DateTime(2026, 1, 2, 0, 5)),
        'Jan 02, 2026 12:05 AM',
      );
      expect(
        formatReceiptDateTime(DateTime(2026, 7, 15, 12, 0)),
        'Jul 15, 2026 12:00 PM',
      );
    });
  });

  group('formatAmount', () {
    test('is formatPeso without the ₱ sign', () {
      expect(formatAmount(0), '0.00');
      expect(formatAmount(6500), '65.00');
      expect(formatAmount(123450), '1,234.50');
      expect(formatAmount(-6900), '-69.00');
      expect(formatPeso(-6900), '-₱69.00');
    });
  });
}
