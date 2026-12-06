import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/menu_item.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_theme.dart';
import 'package:pos_flutter/widgets/app_button.dart';
import 'package:pos_flutter/widgets/app_icon_button.dart';
import 'package:pos_flutter/widgets/app_switch.dart';
import 'package:pos_flutter/widgets/app_text_field.dart';
import 'package:pos_flutter/widgets/category_tab.dart';
import 'package:pos_flutter/widgets/count_badge.dart';
import 'package:pos_flutter/widgets/menu_tile.dart';
import 'package:pos_flutter/widgets/number_keypad.dart';
import 'package:pos_flutter/widgets/option_chip.dart';
import 'package:pos_flutter/widgets/search_field.dart';
import 'package:pos_flutter/widgets/segmented_control.dart';
import 'package:pos_flutter/widgets/status_chip.dart';

/// Puts one component on a screen with the app theme, so it can be tested
/// on its own.
Future<void> pumpComponent(WidgetTester tester, Widget child) {
  return tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(body: Center(child: child)),
    ),
  );
}

void main() {
  group('AppButton', () {
    testWidgets('calls onPressed when tapped', (tester) async {
      var taps = 0;
      await pumpComponent(
        tester,
        AppButton(
          label: 'Charge ₱625.00',
          variant: AppButtonVariant.charge,
          onPressed: () => taps++,
        ),
      );

      await tester.tap(find.text('Charge ₱625.00'));
      expect(taps, 1);
    });

    testWidgets('is faded and ignores taps when disabled', (tester) async {
      await pumpComponent(
        tester,
        const AppButton(label: 'Hold', onPressed: null),
      );

      final opacity = tester.widget<Opacity>(
        find.ancestor(of: find.text('Hold'), matching: find.byType(Opacity)),
      );
      expect(opacity.opacity, AppOpacity.disabled);
      // Tapping a disabled button must not throw or do anything.
      await tester.tap(find.text('Hold'), warnIfMissed: false);
    });

    testWidgets('meets the size tokens', (tester) async {
      await pumpComponent(
        tester,
        AppButton(
          label: 'New order',
          size: AppButtonSize.large,
          onPressed: () {},
        ),
      );
      expect(tester.getSize(find.byType(AppButton)).height, 56);
    });
  });

  testWidgets('AppIconButton is 44×44 and found by its label', (tester) async {
    var taps = 0;
    await pumpComponent(
      tester,
      AppIconButton(
        icon: Icons.add,
        semanticLabel: 'Add Americano',
        onPressed: () => taps++,
      ),
    );

    expect(tester.getSize(find.byType(AppIconButton)), const Size(44, 44));
    await tester.tap(find.bySemanticsLabel('Add Americano'));
    expect(taps, 1);
  });

  testWidgets('CategoryTab shows its count and reports taps', (tester) async {
    var taps = 0;
    await pumpComponent(
      tester,
      CategoryTab(
        label: 'Coffee',
        count: 6,
        isActive: true,
        onTap: () => taps++,
      ),
    );

    expect(find.text('Coffee'), findsOneWidget);
    expect(find.text('6'), findsOneWidget);
    await tester.tap(find.text('Coffee'));
    expect(taps, 1);
  });

  testWidgets('StatusChip and QtyBadge show the right text', (tester) async {
    await pumpComponent(
      tester,
      const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          StatusChip(type: StatusChipType.paid),
          StatusChip(type: StatusChipType.voided),
          StatusChip(type: StatusChipType.refunded),
          StatusChip(type: StatusChipType.cash),
          StatusChip(type: StatusChipType.gcash),
          StatusChip(type: StatusChipType.soldOut),
          QtyBadge(quantity: 2),
        ],
      ),
    );

    for (final label in [
      'Paid',
      'Voided',
      'Refunded',
      'Cash',
      'GCash',
      'Sold out',
      '×2',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('AppSwitch flips its value when tapped', (tester) async {
    var value = false;
    await pumpComponent(
      tester,
      // StatefulBuilder gives the test a mini setState, so the switch
      // redraws with the new value like it would on a real screen.
      StatefulBuilder(
        builder: (context, setState) => AppSwitch(
          value: value,
          onChanged: (newValue) => setState(() => value = newValue),
        ),
      ),
    );

    await tester.tap(find.byType(AppSwitch));
    await tester.pumpAndSettle();
    expect(value, isTrue);
    await tester.tap(find.byType(AppSwitch));
    await tester.pumpAndSettle();
    expect(value, isFalse);
  });

  testWidgets('SegmentedControl reports the tapped segment', (tester) async {
    String? picked;
    await pumpComponent(
      tester,
      SizedBox(
        width: 400,
        child: SegmentedControl<String>(
          segments: const [
            Segment(value: 'cash', label: 'Cash'),
            Segment(value: 'gcash', label: 'GCash'),
          ],
          selected: 'cash',
          onChanged: (value) => picked = value,
        ),
      ),
    );

    await tester.tap(find.text('GCash'));
    expect(picked, 'gcash');
  });

  testWidgets('AppTextField shows its label and error', (tester) async {
    await pumpComponent(
      tester,
      const SizedBox(
        width: 400,
        child: AppTextField(
          label: 'Customer name',
          errorText: 'Enter the customer name.',
        ),
      ),
    );

    expect(find.text('Customer name'), findsOneWidget);
    expect(find.text('Enter the customer name.'), findsOneWidget);
  });

  testWidgets('SearchField reports typing and can be cleared', (tester) async {
    final typed = <String>[];
    await pumpComponent(
      tester,
      SizedBox(width: 400, child: SearchField(onChanged: typed.add)),
    );

    expect(find.byIcon(Icons.close), findsNothing);
    await tester.enterText(find.byType(TextField), 'latte');
    await tester.pump();
    expect(typed.last, 'latte');

    await tester.tap(find.byIcon(Icons.close));
    await tester.pump();
    expect(typed.last, '');
    expect(find.text('latte'), findsNothing);
  });

  testWidgets('NumberKeypad: digits, backspace, long-press clears', (
    tester,
  ) async {
    final events = <String>[];
    await pumpComponent(
      tester,
      SizedBox(
        width: 400,
        child: NumberKeypad(
          onDigits: events.add,
          onBackspace: () => events.add('⌫'),
          onClear: () => events.add('clear'),
        ),
      ),
    );

    await tester.tap(find.text('7'));
    await tester.tap(find.text('00'));
    await tester.tap(find.byIcon(Icons.backspace_outlined));
    await tester.longPress(find.byIcon(Icons.backspace_outlined));
    expect(events, ['7', '00', '⌫', 'clear']);

    // Keys are 54px tall; 4 rows + 3 gaps of 8.
    expect(tester.getSize(find.byType(NumberKeypad)).height, 4 * 54 + 3 * 8);
  });

  testWidgets('NumberKeypad without 00 (for PINs) keeps 0 in place', (
    tester,
  ) async {
    Future<Offset> zeroPosition({required bool showDoubleZero}) async {
      await pumpComponent(
        tester,
        SizedBox(
          width: 320,
          child: NumberKeypad(
            onDigits: (_) {},
            onBackspace: () {},
            onClear: () {},
            showDoubleZero: showDoubleZero,
          ),
        ),
      );
      return tester.getCenter(find.text('0'));
    }

    final withDoubleZero = await zeroPosition(showDoubleZero: true);
    expect(find.text('00'), findsOneWidget);
    final withoutDoubleZero = await zeroPosition(showDoubleZero: false);
    expect(find.text('00'), findsNothing);
    expect(withoutDoubleZero, withDoubleZero);
  });

  testWidgets('OptionChip shows a check when selected and reports taps', (
    tester,
  ) async {
    var taps = 0;
    await pumpComponent(
      tester,
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          OptionChip(label: 'Oat milk +₱35', isSelected: true, onTap: () {}),
          OptionChip(
            label: 'Vanilla syrup +₱25',
            isSelected: false,
            onTap: () => taps++,
          ),
        ],
      ),
    );

    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(
      tester.getSemantics(find.text('Oat milk +₱35')),
      isSemantics(isSelected: true, isButton: true),
    );
    await tester.tap(find.text('Vanilla syrup +₱25'));
    expect(taps, 1);
    // At least 44px tall, for fingers.
    expect(
      tester.getSize(find.byType(OptionChip).first).height,
      greaterThanOrEqualTo(44),
    );
  });

  group('MenuTile', () {
    const item = MenuItem(
      id: 'milk',
      name: 'Strawberry Milk',
      categoryId: 'non-coffee',
      sizes: [
        MenuSize(name: 'Regular', price: 14500),
        MenuSize(name: 'Large', price: 16500),
      ],
    );

    Widget tile(MenuItem item, VoidCallback onTap) => SizedBox(
      width: 260,
      height: 150,
      child: MenuTile(item: item, categoryName: 'Non-Coffee', onTap: onTap),
    );

    testWidgets('shows sizes and the first price, and adds on tap', (
      tester,
    ) async {
      var taps = 0;
      await pumpComponent(tester, tile(item, () => taps++));
      expect(find.text('Regular · Large'), findsOneWidget);
      expect(find.text('₱145.00'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Add Strawberry Milk'));
      expect(taps, 1);
    });

    testWidgets('sold out: chip instead of +, and taps do nothing', (
      tester,
    ) async {
      var taps = 0;
      const soldOut = MenuItem(
        id: 'milk',
        name: 'Strawberry Milk',
        categoryId: 'non-coffee',
        sizes: [MenuSize(name: 'Regular', price: 14500)],
        isAvailable: false,
      );
      await pumpComponent(tester, tile(soldOut, () => taps++));
      expect(find.text('Sold out'), findsOneWidget);
      expect(find.bySemanticsLabel('Add Strawberry Milk'), findsNothing);
      await tester.tap(find.text('Strawberry Milk'));
      expect(taps, 0);
    });
  });
}
