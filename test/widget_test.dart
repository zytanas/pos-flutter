import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:pos_flutter/main.dart';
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

  testWidgets('Charge saves the order as a sale and clears the cart', (
    WidgetTester tester,
  ) async {
    await openApp(tester);

    // 2 × Café Latte (₱140) + 1 × Ensaymada (₱65) = ₱345.00
    await tester.tap(find.text('Café Latte'));
    await tester.tap(find.text('Café Latte').first);
    await tester.tap(find.text('Ensaymada'));
    await tester.pump();

    await tester.tap(find.text('Charge ₱345.00'));
    await pumpUntilFound(tester, find.text('Order #1 saved · ₱345.00'));
    expect(find.text('Charge ₱0.00'), findsOneWidget);

    // Read the sale back from the database (real work, so use runAsync).
    final sale = await tester.runAsync(() => db.getSale(1));
    expect(sale, isNotNull);
    expect(sale!.total, 34500);
    expect(sale.items.length, 2);
    expect(sale.items[0].name, 'Café Latte');
    expect(sale.items[0].quantity, 2);
    expect(sale.items[0].lineTotal, 28000);
  });
}
