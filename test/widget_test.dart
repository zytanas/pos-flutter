import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/main.dart';
import 'package:pos_flutter/utils/currency.dart';

void main() {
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
    // Use the 1280x800 landscape tablet size from the design reference.
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const PosApp());

    // Empty cart to start.
    expect(find.text('No items yet.\nTap a menu item to add it.'), findsOneWidget);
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
}
