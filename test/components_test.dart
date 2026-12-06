import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_theme.dart';
import 'package:pos_flutter/widgets/app_button.dart';
import 'package:pos_flutter/widgets/app_icon_button.dart';
import 'package:pos_flutter/widgets/app_switch.dart';
import 'package:pos_flutter/widgets/app_text_field.dart';
import 'package:pos_flutter/widgets/category_tab.dart';
import 'package:pos_flutter/widgets/count_badge.dart';
import 'package:pos_flutter/widgets/number_keypad.dart';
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
}
