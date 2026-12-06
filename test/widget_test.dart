import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:pos_flutter/main.dart';
import 'package:pos_flutter/models/discount.dart';
import 'package:pos_flutter/models/payment.dart';
import 'package:pos_flutter/screens/payment_dialog.dart';
import 'package:pos_flutter/services/database_service.dart';
import 'package:pos_flutter/utils/currency.dart';

void main() {
  // Tests run on the PC, not on Android, so they use the "ffi" version of
  // SQLite instead of the Android one.
  late DatabaseService db;

  setUp(() {
    db = DatabaseService(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath, // a fresh, empty database for each test
    );
  });

  tearDown(() => db.close());

  /// Widget tests run on a fake clock, so real work like database calls
  /// never finishes on its own. This lets a little real time pass
  /// (`runAsync`), redraws, and repeats until [finder] shows up.
  Future<void> pumpUntilFound(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect(finder, findsWidgets);
  }

  /// Opens the app at the 1280x800 tablet size and waits for the menu to
  /// load from the database.
  Future<void> openApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // Open (and seed) the database on the real clock first. Opening it on
    // the fake clock never finishes.
    await tester.runAsync(() => db.getMenuItems());

    await tester.pumpWidget(PosApp(databaseService: db));
    await pumpUntilFound(tester, find.text('Americano'));
  }

  group('formatPeso', () {
    test('formats centavos as pesos', () {
      expect(formatPeso(0), '₱0.00');
      expect(formatPeso(14000), '₱140.00');
      expect(formatPeso(123450), '₱1,234.50');
      expect(formatPeso(100000005), '₱1,000,000.05');
      expect(formatPeso(-2500), '-₱25.00');
    });
  });

  testWidgets('Order screen: add, change quantity, filter, clear', (
    WidgetTester tester,
  ) async {
    await openApp(tester);

    // Menu came from the seeded database; empty cart to start.
    expect(find.text('Americano'), findsOneWidget);
    expect(
      find.text('No items yet.\nTap a menu item to add it.'),
      findsOneWidget,
    );
    expect(find.text('Charge ₱0.00'), findsOneWidget);

    // Tap Café Latte twice → quantity 2, total ₱280.00.
    await tester.tap(find.text('Café Latte'));
    await tester.tap(find.text('Café Latte').first);
    await tester.pump();
    expect(find.text('Charge ₱280.00'), findsOneWidget);

    // + then − on the cart row.
    await tester.tap(find.byTooltip('Increase quantity'));
    await tester.pump();
    expect(find.text('Charge ₱420.00'), findsOneWidget);
    await tester.tap(find.byTooltip('Decrease quantity'));
    await tester.pump();
    expect(find.text('Charge ₱280.00'), findsOneWidget);

    // Pastries tab hides coffee items.
    await tester.tap(find.text('Pastries'));
    await tester.pump();
    expect(find.text('Ensaymada'), findsOneWidget);
    expect(find.text('Americano'), findsNothing);

    // Clear (with confirmation) empties the cart.
    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear order'));
    await tester.pumpAndSettle();
    expect(find.text('Charge ₱0.00'), findsOneWidget);
  });

  /// Adds 2 × Café Latte (₱140) + 1 × Ensaymada (₱65) = ₱345.00, then
  /// presses Charge to open the payment dialog.
  Future<void> addOrderAndCharge(WidgetTester tester) async {
    await tester.tap(find.text('Café Latte'));
    await tester.tap(find.text('Café Latte').first);
    await tester.tap(find.text('Ensaymada'));
    await tester.pump();
    await tester.tap(find.text('Charge ₱345.00'));
    await tester.pumpAndSettle();
    expect(find.text('Payment'), findsOneWidget);
  }

  /// Text inside the payment dialog only. Some amounts also appear behind
  /// it, e.g. ₱155.00 is the Spanish Latte's price on the menu.
  Finder inDialog(String text) => find.descendant(
    of: find.byType(PaymentDialog),
    matching: find.text(text),
  );

  /// The dialog's Confirm button. Its label includes the amount
  /// ("Confirm ₱345.00"), so find the text starting with "Confirm", then the
  /// button around it.
  Finder confirmButton() => find.ancestor(
    of: find.textContaining(RegExp(r'^Confirm')),
    matching: find.byType(FilledButton),
  );

  bool isConfirmEnabled(WidgetTester tester) =>
      tester.widget<FilledButton>(confirmButton()).onPressed != null;

  testWidgets('Cash payment: change, save, order complete, new order', (
    WidgetTester tester,
  ) async {
    await openApp(tester);
    await addOrderAndCharge(tester);

    // Nothing entered yet → can't confirm.
    expect(find.text('Total due'), findsOneWidget);
    expect(find.text('Enter the cash received.'), findsOneWidget);
    expect(isConfirmEnabled(tester), isFalse);

    // ₱100 and ₱200 can't pay ₱345, so they're disabled.
    final button100 = find.widgetWithText(OutlinedButton, '₱100');
    expect(tester.widget<OutlinedButton>(button100).onPressed, isNull);

    // Typing too little shows how much is missing.
    await tester.enterText(find.byType(TextField), '300');
    await tester.pump();
    expect(find.text('Short by'), findsOneWidget);
    expect(inDialog('₱45.00'), findsOneWidget);
    expect(isConfirmEnabled(tester), isFalse);

    // ₱500 quick button → change ₱155.00.
    await tester.tap(find.text('₱500'));
    await tester.pump();
    expect(inDialog('₱155.00'), findsOneWidget);
    expect(isConfirmEnabled(tester), isTrue);

    await tester.tap(confirmButton());
    await pumpUntilFound(tester, find.text('Order #1 complete'));
    expect(find.text('Change ₱155.00'), findsOneWidget);

    // Saved with the payment details (real work, so use runAsync).
    final sale = (await tester.runAsync(() => db.getSale(1)))!;
    expect(sale.subtotal, 34500);
    expect(sale.total, 34500);
    expect(sale.items.length, 2);
    expect(sale.items[0].name, 'Café Latte');
    expect(sale.items[0].quantity, 2);
    expect(sale.payment!.method, PaymentMethod.cash);
    expect(sale.payment!.cashReceived, 50000);
    expect(sale.payment!.changeAmount, 15500);
    expect(sale.discount, isNull);

    // New Order → back to an empty cart.
    await tester.tap(find.text('New Order'));
    await tester.pumpAndSettle();
    expect(find.text('Charge ₱0.00'), findsOneWidget);
  });

  testWidgets('Senior discount with GCash payment', (
    WidgetTester tester,
  ) async {
    await openApp(tester);
    await addOrderAndCharge(tester);

    // Turn on the discount: 20% of ₱345.00 = ₱69.00 → ₱276.00 due.
    await tester.tap(find.text('Senior Citizen / PWD'));
    await tester.pump();
    expect(inDialog('−₱69.00'), findsOneWidget);
    expect(inDialog('₱276.00'), findsOneWidget);

    // Switch to GCash: no cash needed, but the name and ID are.
    await tester.tap(find.text('GCash'));
    await tester.pump();
    expect(
      find.text("Enter the customer's name for the discount."),
      findsOneWidget,
    );
    expect(isConfirmEnabled(tester), isFalse);

    await tester.enterText(
      find.widgetWithText(TextField, 'Customer name'),
      '  Lola Remedios ',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Senior Citizen ID number'),
      'SC-12345',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'GCash reference no. (optional)'),
      '1029384756',
    );
    await tester.pump();
    expect(isConfirmEnabled(tester), isTrue);

    await tester.tap(confirmButton());
    await pumpUntilFound(tester, find.text('Order #1 complete'));
    expect(find.text('Total ₱276.00 · Paid by GCash'), findsOneWidget);

    final sale = (await tester.runAsync(() => db.getSale(1)))!;
    expect(sale.subtotal, 34500);
    expect(sale.discountAmount, 6900);
    expect(sale.total, 27600);
    expect(sale.discount!.type, DiscountType.seniorCitizen);
    expect(sale.discount!.customerName, 'Lola Remedios'); // trimmed
    expect(sale.discount!.idNumber, 'SC-12345');
    expect(sale.payment!.method, PaymentMethod.gcash);
    expect(sale.payment!.gcashReference, '1029384756');
    expect(sale.payment!.changeAmount, 0);
  });

  testWidgets('Cancel closes the dialog without saving', (
    WidgetTester tester,
  ) async {
    await openApp(tester);
    await addOrderAndCharge(tester);

    await tester.tap(find.text('Exact'));
    await tester.pump();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // Dialog gone, cart unchanged, nothing saved.
    expect(find.text('Payment'), findsNothing);
    expect(find.text('Charge ₱345.00'), findsOneWidget);
    expect(await tester.runAsync(() => db.getSale(1)), isNull);
  });
}
