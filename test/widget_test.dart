import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:pos_flutter/main.dart';
import 'package:pos_flutter/models/app_settings.dart';
import 'package:pos_flutter/models/audit_entry.dart';
import 'package:pos_flutter/models/discount.dart';
import 'package:pos_flutter/models/menu_item.dart';
import 'package:pos_flutter/models/payment.dart';
import 'package:pos_flutter/models/sale.dart';
import 'package:pos_flutter/models/sale_reversal.dart';
import 'package:pos_flutter/models/staff_member.dart';
import 'package:pos_flutter/screens/activity_log_screen.dart';
import 'package:pos_flutter/screens/order_complete_screen.dart';
import 'package:pos_flutter/screens/payment_dialog.dart';
import 'package:pos_flutter/services/backup_service.dart';
import 'package:pos_flutter/services/database_service.dart';
import 'package:pos_flutter/services/settings_service.dart';
import 'package:pos_flutter/services/staff_service.dart';
import 'package:pos_flutter/utils/currency.dart';
import 'package:pos_flutter/utils/pin_hash.dart';
import 'package:pos_flutter/utils/recovery_code.dart';
import 'package:pos_flutter/widgets/app_button.dart';
import 'package:pos_flutter/widgets/app_text_field.dart';
import 'package:pos_flutter/widgets/category_list_tile.dart';
import 'package:pos_flutter/widgets/category_tab.dart';
import 'package:pos_flutter/widgets/app_switch.dart';
import 'package:pos_flutter/widgets/menu_item_row.dart';
import 'package:pos_flutter/widgets/menu_tile.dart';
import 'package:pos_flutter/widgets/nav_rail.dart';
import 'package:pos_flutter/widgets/number_keypad.dart';
import 'package:pos_flutter/widgets/receipt_paper.dart';
import 'package:pos_flutter/widgets/sale_detail_panel.dart';
import 'package:pos_flutter/widgets/sales_table.dart';
import 'package:pos_flutter/widgets/search_field.dart';
import 'package:pos_flutter/widgets/settings_nav.dart';

void main() {
  // Tests run on the PC, not on Android, so they use the "ffi" version of
  // SQLite instead of the Android one.
  late DatabaseService db;

  /// Made by openApp, from the `db` of the test.
  late SettingsService settings;
  late StaffService staff;
  late BackupService backups;

  /// The fake share sheet and file picker for backups: what the share
  /// sheet answers, the files it was given, and the file 'picked'.
  var shareAnswer = true;
  final sharedFiles = <String>[];
  String? pickedPath;

  /// The staff openApp adds: owner Maria (PIN 2468, recovery code
  /// AAAA-BBBB-CCCC) and cashier Ana (PIN 1357).
  late StaffMember maria;
  late StaffMember ana;

  // PIN hashes are slow on purpose (a third of a second each), so they're
  // made once for all the tests.
  late String mariaPinHash;
  late String anaPinHash;
  late String recoveryHash;

  setUpAll(() {
    mariaPinHash = createPinHash('2468');
    anaPinHash = createPinHash('1357');
    recoveryHash = createPinHash(normalizeRecoveryCode('AAAA-BBBB-CCCC'));
  });

  setUp(() {
    db = DatabaseService(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath, // a fresh, empty database for each test
    );
    shareAnswer = true;
    sharedFiles.clear();
    pickedPath = null;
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
  ///
  /// The app starts on the lock screen. Unless told otherwise, this adds
  /// Maria (owner) and Ana (cashier), and signs Ana in, so tests start on
  /// the Order screen as a cashier. [signInAs]: 'Maria', 'Ana', or null to
  /// stay on the lock screen. [addStaff] false = a brand new tablet.
  Future<void> openApp(
    WidgetTester tester, {
    String? signInAs = 'Ana',
    bool addStaff = true,
  }) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // Open (and seed) the database on the real clock first. Opening it on
    // the fake clock never finishes.
    await tester.runAsync(() => db.getMenu());

    settings = SettingsService(db);
    await tester.runAsync(() => settings.load());

    staff = StaffService(db);
    backups = BackupService(
      db,
      share: (path) async {
        sharedFiles.add(path);
        return shareAnswer;
      },
      pick: () async {
        final path = pickedPath;
        return path == null ? null : File(path).openRead();
      },
    );
    await tester.runAsync(() => backups.load());
    if (addStaff) {
      await tester.runAsync(() async {
        maria = await db.insertStaff(
          name: 'Maria',
          role: StaffRole.owner,
          pinHash: mariaPinHash,
          recoveryHash: recoveryHash,
          action: AuditAction.ownerPinSet,
        );
        ana = await db.insertStaff(
          name: 'Ana',
          role: StaffRole.cashier,
          pinHash: anaPinHash,
          action: AuditAction.staffAdded,
        );
      });
    }
    if (signInAs != null) {
      // A shortcut past the lock screen (signing in for real checks the
      // slow PIN hash; the lock screen tests do that).
      final member = signInAs == 'Maria' ? maria : ana;
      db.signedInStaffId = member.id;
      staff.signedIn.value = member;
    }

    await tester.pumpWidget(
      PosApp(
        databaseService: db,
        settingsService: settings,
        staffService: staff,
        backupService: backups,
      ),
    );
    await pumpUntilFound(
      tester,
      signInAs != null
          ? find.text('Americano')
          : addStaff
          ? find.text("Who's working?")
          : find.text('Welcome! Set up the owner'),
    );
  }

  /// The "Add to order · ₱…" button in the size/add-on picker.
  Finder addToOrderButton() => find.textContaining('Add to order');

  /// Taps a menu tile (or its + button, via [tile]). Drinks open the
  /// size/add-on picker: this keeps the default choice (Regular, no
  /// add-ons) and taps "Add to order". Pastries are added straight away.
  Future<void> addItem(WidgetTester tester, String name, {Finder? tile}) async {
    await tester.tap(tile ?? find.text(name).first);
    await tester.pumpAndSettle();
    if (addToOrderButton().evaluate().isNotEmpty) {
      await tester.tap(addToOrderButton());
      await tester.pumpAndSettle();
    }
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
    await addItem(tester, 'Café Latte');
    await addItem(tester, 'Café Latte');
    expect(find.text('Charge ₱280.00'), findsOneWidget);

    // The tile shows an amber ×2 badge; the cart header shows the start
    // time.
    expect(find.text('×2'), findsOneWidget);
    expect(find.textContaining(RegExp(r'^Today · \d')), findsOneWidget);

    // + then − on the cart card.
    await tester.tap(find.bySemanticsLabel('Increase Café Latte'));
    await tester.pump();
    expect(find.text('Charge ₱420.00'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Decrease Café Latte'));
    await tester.pump();
    expect(find.text('Charge ₱280.00'), findsOneWidget);

    // Pastries tab hides coffee items.
    // (Tiles show their category too, so tap the tab itself.)
    await tester.tap(find.widgetWithText(CategoryTab, 'Pastries'));
    await tester.pump();
    expect(find.text('Ensaymada'), findsOneWidget);
    expect(find.text('Americano'), findsNothing);

    // Clear (with confirmation) empties the cart.
    await tester.tap(find.bySemanticsLabel('Clear cart'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear order'));
    await tester.pumpAndSettle();
    expect(find.text('Charge ₱0.00'), findsOneWidget);
  });

  testWidgets('Order screen: search, tab counts, remove', (
    WidgetTester tester,
  ) async {
    await openApp(tester);

    // Tabs show how many items each category has (the seeded menu).
    final pastriesTab = find.ancestor(
      of: find.text('Pastries'),
      matching: find.byType(CategoryTab),
    );
    expect(
      find.descendant(of: pastriesTab, matching: find.text('3')),
      findsOneWidget,
    );

    // Search filters by name, ignoring upper/lower case.
    await tester.enterText(find.byType(SearchField), 'LATTE');
    await tester.pump();
    expect(find.text('Café Latte'), findsOneWidget);
    expect(find.text('Americano'), findsNothing);
    // Drinks list their sizes under the name.
    expect(find.text('Regular · Large'), findsWidgets);

    await tester.enterText(find.byType(SearchField), 'zzz');
    await tester.pump();
    expect(find.text('No items match "zzz".'), findsOneWidget);

    await tester.enterText(find.byType(SearchField), '');
    await tester.pump();
    expect(find.text('Americano'), findsOneWidget);

    // The + on a tile adds it too; the red button removes the line.
    await addItem(
      tester,
      'Americano',
      tile: find.bySemanticsLabel('Add Americano'),
    );
    expect(find.text('Charge ₱120.00'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Remove Americano'));
    await tester.pump();
    expect(find.text('Charge ₱0.00'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget); // start time reset
  });

  testWidgets('Add Senior / PWD discount opens payment with it on', (
    WidgetTester tester,
  ) async {
    await openApp(tester);
    await addItem(tester, 'Café Latte');

    await tester.tap(find.text('Add Senior / PWD discount'));
    await tester.pumpAndSettle();

    // 20% of ₱140.00 = ₱28.00, already applied.
    expect(
      find.descendant(
        of: find.byType(PaymentDialog),
        matching: find.text('−₱28.00'),
      ),
      findsOneWidget,
    );
  });

  /// Taps a section in the navigation rail. (The order screen also has a
  /// "Menu" title, so look only inside the rail.)
  Future<void> goTo(WidgetTester tester, String section) async {
    await tester.tap(
      find.descendant(
        of: find.byType(AppNavRail),
        matching: find.text(section),
      ),
    );
    await tester.pump();
  }

  /// Types [pin] on the PIN screen's keypad.
  Future<void> typePin(WidgetTester tester, String pin) async {
    for (final digit in pin.split('')) {
      // The last keypad is the one on top (a dialog's, if one is open).
      await tester.tap(
        find.descendant(
          of: find.byType(NumberKeypad).last,
          matching: find.text(digit),
        ),
      );
    }
    await tester.pump();
  }

  AppButton buttonLabelled(WidgetTester tester, String label) =>
      tester.widget<AppButton>(find.widgetWithText(AppButton, label));

  /// The app going to the background (home button, screen off) and back.
  /// Android goes through these states in this order.
  Future<void> sendToBackgroundAndBack(WidgetTester tester) async {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
  }

  testWidgets('Order screen: backup reminder after a week, and it can be '
      'hidden', (WidgetTester tester) async {
    // The first sale was 8 days ago and there has never been a backup.
    await tester.runAsync(
      () => db.insertSale(
        Sale(
          createdAt: DateTime.now().subtract(const Duration(days: 8)),
          subtotal: 15000,
          total: 15000,
          items: const [],
          payment: const Payment.cash(cashReceived: 15000, changeAmount: 0),
        ),
      ),
    );
    await openApp(tester);
    expect(
      find.text(
        'No backup yet. The owner can back up in Settings → Backup & '
        'restore.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.bySemanticsLabel('Hide backup reminder'));
    await tester.pump();
    expect(find.textContaining('No backup yet.'), findsNothing);
  });

  testWidgets('Navigation rail: sections, Lock, and the cart survives', (
    WidgetTester tester,
  ) async {
    await openApp(tester);

    // Put something in the cart first.
    await addItem(tester, 'Café Latte');
    expect(find.text('Charge ₱140.00'), findsOneWidget);

    // History is open to everyone.
    await goTo(tester, 'History');
    expect(find.text('Sales history'), findsOneWidget);
    // The order screen is hidden (but kept alive) meanwhile.
    expect(find.text('Americano'), findsNothing);

    // The owner sections ask a cashier for the owner PIN first.
    for (final section in ['Menu', 'Reports', 'Settings']) {
      await goTo(tester, section);
      expect(find.text('Enter owner PIN'), findsOneWidget);
      expect(find.textContaining('Coming in phase'), findsNothing);
    }

    // The rail shows who is signed in. Lock signs out.
    expect(find.bySemanticsLabel('Signed in: Ana'), findsOneWidget);
    await goTo(tester, 'Lock');
    await pumpUntilFound(tester, find.text("Who's working?"));
    expect(staff.current, isNull);
    expect(find.text('Americano'), findsNothing);

    // Sign in again: wrong PIN first.
    await tester.tap(find.text('Ana'));
    await tester.pump();
    expect(find.text('Hi, Ana'), findsOneWidget);
    expect(find.text('Forgot PIN?'), findsNothing); // owner only
    await typePin(tester, '9999');
    await tester.tap(find.text('Sign in'));
    await pumpUntilFound(tester, find.text('Wrong PIN. Try again.'));
    await typePin(tester, '1357');
    await tester.tap(find.text('Sign in'));

    // Back on the Order screen, with the cart still there.
    await pumpUntilFound(tester, find.text('Americano'));
    expect(find.text('Charge ₱140.00'), findsOneWidget);
    expect(staff.current!.name, 'Ana');
  });

  testWidgets('Cashier: owner PIN unlocks, leaving or background locks it', (
    WidgetTester tester,
  ) async {
    await openApp(tester);
    await goTo(tester, 'Menu');
    expect(find.text('Enter owner PIN'), findsOneWidget);

    // Unlock needs at least 4 digits; a wrong PIN is refused.
    await typePin(tester, '111');
    expect(buttonLabelled(tester, 'Unlock').onPressed, isNull);
    await typePin(tester, '1');
    await tester.tap(find.text('Unlock'));
    await pumpUntilFound(tester, find.text('Wrong PIN. Try again.'));
    expect(find.bySemanticsLabel('0 digits entered'), findsOneWidget);

    await typePin(tester, '2468');
    await tester.tap(find.text('Unlock'));
    await pumpUntilFound(tester, find.text('12 items · drag to reorder'));
    expect(find.text('Owner mode'), findsOneWidget);

    // Owner mode opens the other owner sections too...
    await goTo(tester, 'Reports');
    expect(find.text('Coming in phase 11'), findsOneWidget);

    // ...until the cashier goes back to Order or History.
    await goTo(tester, 'Order');
    await goTo(tester, 'Reports');
    expect(find.text('Enter owner PIN'), findsOneWidget);

    // Going to the background ends it too, but Ana stays signed in.
    await typePin(tester, '2468');
    await tester.tap(find.text('Unlock'));
    await pumpUntilFound(tester, find.text('Coming in phase 11'));
    // Let the hidden Menu screen finish loading before it's locked again.
    await pumpUntilFound(tester, find.byType(MenuItemRow, skipOffstage: false));
    await sendToBackgroundAndBack(tester);
    await pumpUntilFound(tester, find.text('Enter owner PIN'));
    expect(find.text("Who's working?"), findsNothing);
    expect(staff.current!.name, 'Ana');
  });

  testWidgets('Owner signed in: owner sections open; background locks the '
      'app', (WidgetTester tester) async {
    await openApp(tester, signInAs: 'Maria');

    await goTo(tester, 'Menu');
    await pumpUntilFound(tester, find.text('12 items · drag to reorder'));
    await goTo(tester, 'Order');
    await goTo(tester, 'Reports');
    expect(find.text('Coming in phase 11'), findsOneWidget);

    // An unattended tablet never keeps the owner's access.
    await sendToBackgroundAndBack(tester);
    await pumpUntilFound(tester, find.text("Who's working?"));
    expect(staff.current, isNull);
  });

  testWidgets('First run: set up the owner, write down the code, signed in', (
    WidgetTester tester,
  ) async {
    await openApp(tester, signInAs: null, addStaff: false);

    expect(buttonLabelled(tester, 'Next').onPressed, isNull);
    await tester.enterText(find.byType(TextField), 'Maria');
    await tester.pump();
    await tester.tap(find.text('Next'));
    await pumpUntilFound(tester, find.text('Choose your owner PIN'));

    // A different PIN the second time starts over.
    await typePin(tester, '2468');
    await tester.tap(find.text('Next'));
    await tester.pump();
    expect(find.text('Enter the PIN again'), findsOneWidget);
    await typePin(tester, '1357');
    await tester.tap(find.text('Save PIN'));
    await tester.pump();
    expect(
      find.text("The PINs didn't match. Choose the PIN again."),
      findsOneWidget,
    );

    await typePin(tester, '2468');
    await tester.tap(find.text('Next'));
    await tester.pump();
    await typePin(tester, '2468');
    await tester.tap(find.text('Save PIN'));
    await pumpUntilFound(tester, find.text('Write down your recovery code'));

    // Done only after ticking "I wrote it down".
    expect(buttonLabelled(tester, 'Done').onPressed, isNull);
    await tester.tap(find.text('I wrote it down and keep it somewhere safe'));
    await tester.pump();
    await tester.tap(find.text('Done'));

    // Signed in as the owner: Menu opens without a PIN.
    await pumpUntilFound(tester, find.text('Americano'));
    expect(staff.current!.name, 'Maria');
    expect(staff.current!.isOwner, isTrue);
    await goTo(tester, 'Menu');
    await pumpUntilFound(tester, find.text('12 items · drag to reorder'));
    final owner = (await tester.runAsync(() => staff.owner()))!;
    final saved = await tester.runAsync(() => db.getStaffPinHash(owner.id));
    expect(saved, isNot(contains('2468')));
  });

  testWidgets('Forgot PIN: the recovery code sets a new owner PIN', (
    WidgetTester tester,
  ) async {
    await openApp(tester, signInAs: null);
    await tester.tap(find.text('Maria'));
    await tester.pump();
    await tester.tap(find.text('Forgot PIN?'));
    await tester.pumpAndSettle();
    expect(find.text('Forgot the owner PIN?'), findsOneWidget);

    // A wrong code is refused.
    await tester.enterText(
      find.widgetWithText(AppTextField, 'Recovery code'),
      'ZZZZ-ZZZZ-ZZZZ',
    );
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await pumpUntilFound(
      tester,
      find.text("That code doesn't match. Check it and try again."),
    );

    // Small letters and spaces are fine.
    await tester.enterText(
      find.widgetWithText(AppTextField, 'Recovery code'),
      'aaaa bbbb cccc',
    );
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await pumpUntilFound(tester, find.text('Choose a new owner PIN'));
    await typePin(tester, '9999');
    await tester.tap(find.text('Next'));
    await tester.pump();
    await typePin(tester, '9999');
    await tester.tap(find.text('Save PIN'));
    await pumpUntilFound(tester, find.text('Write down your recovery code'));
    await tester.tap(find.text('I wrote it down and keep it somewhere safe'));
    await tester.pump();
    await tester.tap(find.text('Done'));

    // Signed in with the new PIN.
    await pumpUntilFound(tester, find.text('Americano'));
    expect(staff.current!.name, 'Maria');
    expect(
      await tester.runAsync(() => staff.checkOwnerPin('9999')),
      PinCheckResult.correct,
    );
    final log = (await tester.runAsync(
      () => db.getAuditLog(from: DateTime(2000), to: DateTime(2100)),
    ))!;
    expect(log.any((e) => e.action == AuditAction.ownerPinRecovered), isTrue);
  });

  /// Opens Menu management: with the owner PIN for a cashier, straight
  /// away for the owner.
  Future<void> unlockMenu(WidgetTester tester) async {
    await goTo(tester, 'Menu');
    if (staff.current?.isOwner != true) {
      await typePin(tester, '2468');
      await tester.tap(find.text('Unlock'));
    }
    await pumpUntilFound(tester, find.textContaining('drag to reorder'));
  }

  /// [matching] inside the Menu management row for [name].
  Finder inRow(String name, Finder matching) => find.descendant(
    of: find.widgetWithText(MenuItemRow, name),
    matching: matching,
  );

  testWidgets('Menu management: categories, sold out, drag to reorder', (
    WidgetTester tester,
  ) async {
    await openApp(tester);
    await unlockMenu(tester);

    // The category column with counts; pick Coffee.
    expect(find.widgetWithText(CategoryListTile, 'Pastries'), findsOneWidget);
    await tester.tap(find.widgetWithText(CategoryListTile, 'Coffee'));
    await tester.pump();
    expect(find.text('6 items · drag to reorder'), findsOneWidget);
    expect(find.text('Ensaymada'), findsNothing);
    expect(find.text('Regular ₱120.00 · Large ₱140.00'), findsOneWidget);

    // Mark Cappuccino sold out: saved, and the Order screen shows it.
    await tester.tap(inRow('Cappuccino', find.byType(AppSwitch)));
    await tester.pump();
    expect(find.text('Sold out'), findsOneWidget);
    await pumpUntilFound(tester, find.text('Sold out'));
    final saved = await tester.runAsync(() => db.getMenu());
    expect(
      saved!.items.firstWhere((i) => i.name == 'Cappuccino').isAvailable,
      isFalse,
    );

    // Drag Mocha (last coffee) above Americano by its handle.
    final mochaHandle = inRow('Mocha', find.byIcon(Icons.drag_indicator));
    final americano = tester.getCenter(find.text('Americano'));
    final gesture = await tester.startGesture(tester.getCenter(mochaHandle));
    await tester.pump(const Duration(milliseconds: 100));
    // Move in small steps, like a finger, to above the first row.
    final start = tester.getCenter(mochaHandle);
    final distance = start.dy - (americano.dy - 60);
    for (var step = 1; step <= 10; step++) {
      await gesture.moveTo(start - Offset(0, distance * step / 10));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Mocha')).dy,
      lessThan(tester.getTopLeft(find.text('Americano')).dy),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    final reordered = await tester.runAsync(() => db.getMenu());
    expect(reordered!.items.first.name, 'Mocha');
    // Pastries keep their places at the end.
    expect(reordered.items.last.name, 'Banana Bread');

    // The Order screen reloaded: Mocha first, Cappuccino greyed out.
    await goTo(tester, 'Order');
    await pumpUntilFound(tester, find.text('Sold out'));
    final cappuccinoTile = find.ancestor(
      of: find.text('Cappuccino'),
      matching: find.byType(MenuTile),
    );
    expect(
      find.descendant(of: cappuccinoTile, matching: find.text('Sold out')),
      findsOneWidget,
    );
    expect(
      tester.getTopLeft(find.text('Mocha')).dy,
      lessThanOrEqualTo(tester.getTopLeft(find.text('Americano')).dy),
    );
    expect(
      tester.getTopLeft(find.text('Mocha')).dx,
      lessThan(tester.getTopLeft(find.text('Americano')).dx),
    );
  });

  testWidgets('Edit item panel: edit, discard, add with checks, delete', (
    WidgetTester tester,
  ) async {
    // As the owner: the test visits the Order screen in between, which
    // would end a cashier's owner mode.
    await openApp(tester, signInAs: 'Maria');
    await unlockMenu(tester);

    /// The panel's text fields, top to bottom: item name, then each
    /// size's name and price.
    Finder field(int index) => find.byType(TextField).at(index);

    Future<void> tapInPanel(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    // --- Edit Café Latte: Large ₱160 → ₱165, no more oat milk. ---
    await tester.tap(find.text('Café Latte'));
    await tester.pumpAndSettle();
    expect(find.text('Edit item'), findsOneWidget);
    expect(tester.widget<TextField>(field(0)).controller!.text, 'Café Latte');
    await tester.enterText(field(4), '165');
    await tapInPanel(find.text('Oat milk +₱35'));
    await tester.tap(find.text('Save changes'));
    await pumpUntilFound(tester, find.text('Café Latte saved.'));
    expect(find.text('Edit item'), findsNothing);
    expect(find.text('Regular ₱140.00 · Large ₱165.00'), findsOneWidget);
    final edited = (await tester.runAsync(db.getMenu))!.items
        .firstWhere((i) => i.id == 'cof-latte');
    expect(edited.sizes.last.price, 16500);
    expect(edited.addOnIds, ['addon-shot', 'addon-vanilla']);

    // --- Unsaved changes ask before they're thrown away. ---
    await tester.tap(find.text('Americano'));
    await tester.pumpAndSettle();
    await tester.enterText(field(0), 'Americano X');
    await tester.tap(find.text('Spanish Latte'));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field(0)).controller!.text, 'Americano X');
    await tester.tap(find.bySemanticsLabel('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('Edit item'), findsNothing);
    expect(find.text('Americano X'), findsNothing);

    // --- Add a new item: the checks first. ---
    await tester.tap(find.text('Add item'));
    await tester.pumpAndSettle();
    expect(find.text('New item'), findsOneWidget);
    await tester.tap(find.text('Add to menu'));
    await tester.pumpAndSettle();
    expect(find.text('Enter the item name.'), findsOneWidget);
    expect(find.text('Enter a price.'), findsOneWidget);

    await tester.enterText(field(0), 'Ube Latte');
    await tapInPanel(find.text('Add size'));
    await tester.enterText(field(2), '0');
    await tester.tap(find.text('Add to menu'));
    await tester.pumpAndSettle();
    // Two sizes need names; a price must be over zero.
    expect(find.text('Name this size.'), findsNWidgets(2));
    expect(find.text('Must be over ₱0.'), findsOneWidget);
    expect(find.text('Enter the item name.'), findsNothing);

    await tester.enterText(field(1), 'Regular');
    await tester.enterText(field(2), '150');
    await tester.enterText(field(3), 'regular');
    await tester.enterText(field(4), '170.5');
    await tester.pumpAndSettle();
    expect(find.text('Already used.'), findsOneWidget);
    await tester.enterText(field(3), 'Large');
    // Letters can't be typed into a price.
    await tester.enterText(field(4), 'abc');
    expect(tester.widget<TextField>(field(4)).controller!.text, '170.5');

    // Into Non-Coffee instead of the first category.
    await tapInPanel(find.byType(DropdownButtonFormField<String>));
    await tester.tap(find.text('Non-Coffee').last);
    await tester.pumpAndSettle();
    await tapInPanel(find.text('Oat milk +₱35'));
    await tester.tap(find.text('Add to menu'));
    await pumpUntilFound(tester, find.text('Ube Latte added to the menu.'));
    // It went last, into Non-Coffee (now 4 items).
    expect(find.text('13 items · drag to reorder'), findsOneWidget);
    await tester.tap(find.widgetWithText(CategoryListTile, 'Non-Coffee'));
    await tester.pumpAndSettle();
    expect(find.text('Regular ₱150.00 · Large ₱170.50'), findsOneWidget);
    expect(
      find.descendant(
        of: find.widgetWithText(CategoryListTile, 'Non-Coffee'),
        matching: find.text('4'),
      ),
      findsOneWidget,
    );

    // --- The Order screen has the changes. ---
    await goTo(tester, 'Order');
    await pumpUntilFound(tester, find.text('Café Latte'));
    await tester.tap(find.text('Café Latte'));
    await tester.pumpAndSettle();
    expect(find.text('Large ₱165'), findsOneWidget);
    expect(find.textContaining('Oat milk'), findsNothing);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // --- Delete it again. ---
    await goTo(tester, 'Menu');
    await tester.tap(find.text('Ube Latte'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete Ube Latte?'), findsOneWidget);
    await tester.tap(find.text('Delete item'));
    await pumpUntilFound(tester, find.text('Ube Latte deleted.'));
    expect(find.text('3 items · drag to reorder'), findsOneWidget);
    expect(find.text('Ube Latte'), findsNothing);
    expect(find.text('Edit item'), findsNothing);
  });

  testWidgets('Categories: add, check names, rename, reorder, delete', (
    WidgetTester tester,
  ) async {
    // As the owner, who stays in owner mode on the Order screen.
    await openApp(tester, signInAs: 'Maria');
    await unlockMenu(tester);

    Finder button(String label) => find.widgetWithText(AppButton, label);
    Finder tile(String name) => find.widgetWithText(CategoryListTile, name);

    // --- Add, with the name checks. ---
    await tester.tap(button('Add category'));
    await tester.pumpAndSettle();
    expect(find.text('New category'), findsOneWidget);
    await tester.tap(button('Add category').last);
    await tester.pumpAndSettle();
    expect(find.text('Enter a category name.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'coffee');
    await tester.tap(button('Add category').last);
    await tester.pumpAndSettle();
    expect(
      find.text('There is already a category called "coffee".'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField), 'Milk Tea');
    await tester.tap(button('Add category').last);
    await pumpUntilFound(
      tester,
      find.text('"Milk Tea" added. Use "Add item" to fill it.'),
    );
    await tester.pumpAndSettle();
    // The new category is selected, and empty.
    expect(find.text('0 items · drag to reorder'), findsOneWidget);
    expect(find.text('No items in this category yet.'), findsOneWidget);

    // --- Rename it. ---
    await tester.tap(find.bySemanticsLabel('Edit category'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Milk Teas');
    await tester.tap(button('Save'));
    await pumpUntilFound(tester, find.text('Renamed to "Milk Teas".'));
    expect(tile('Milk Teas'), findsOneWidget);

    // --- A category with items can't be deleted. ---
    await tester.tap(tile('Pastries'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Edit category'));
    await tester.pumpAndSettle();
    expect(find.textContaining('first move its 3 items'), findsOneWidget);
    expect(tester.widget<AppButton>(button('Delete')).onPressed, isNull);
    await tester.tap(button('Cancel'));
    await tester.pumpAndSettle();

    // --- Hold Milk Teas and drag it to the top. ---
    final start = tester.getCenter(tile('Milk Teas'));
    final target = tester.getCenter(tile('Coffee')).dy - 30;
    final gesture = await tester.startGesture(start);
    await tester.pump(const Duration(seconds: 1)); // longer than a long press
    for (var step = 1; step <= 10; step++) {
      await gesture.moveTo(
        Offset(start.dx, start.dy - (start.dy - target) * step / 10),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    final menu = (await tester.runAsync(db.getMenu))!;
    expect(menu.categories.map((c) => c.name), [
      'Milk Teas',
      'Coffee',
      'Non-Coffee',
      'Pastries',
    ]);

    // The Order screen's tabs follow.
    await goTo(tester, 'Order');
    await pumpUntilFound(tester, find.text('Milk Teas'));
    expect(
      tester.getCenter(find.text('Milk Teas')).dx,
      lessThan(tester.getCenter(find.text('Coffee').first).dx),
    );

    // --- Delete the empty one. ---
    await goTo(tester, 'Menu');
    await tester.tap(tile('Milk Teas'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Edit category'));
    await tester.pumpAndSettle();
    await tester.tap(button('Delete'));
    await pumpUntilFound(tester, find.text('"Milk Teas" deleted.'));
    expect(tile('Milk Teas'), findsNothing);
    expect(find.text('12 items · drag to reorder'), findsOneWidget);
  });

  testWidgets('Add-ons: add, edit, delete; drinks offer the changes', (
    WidgetTester tester,
  ) async {
    await openApp(tester);
    await unlockMenu(tester);
    Finder button(String label) => find.widgetWithText(AppButton, label);
    Finder field(int index) => find.byType(TextField).at(index);

    await tester.tap(find.widgetWithText(CategoryListTile, 'Add-ons'));
    await tester.pumpAndSettle();
    expect(find.text('4 add-ons · drag to reorder'), findsOneWidget);
    expect(find.text('Free'), findsOneWidget); // Warmed

    // --- Add one, with the checks. ---
    await tester.tap(button('Add add-on'));
    await tester.pumpAndSettle();
    expect(find.text('New add-on'), findsOneWidget);
    await tester.tap(button('Add add-on').last);
    await tester.pumpAndSettle();
    expect(find.text('Enter the add-on name.'), findsOneWidget);
    expect(find.text('Enter a price (0 if free).'), findsOneWidget);
    await tester.enterText(field(0), 'oat milk');
    await tester.enterText(field(1), '15');
    await tester.pumpAndSettle();
    expect(
      find.text('There is already an add-on called "oat milk".'),
      findsOneWidget,
    );
    await tester.enterText(field(0), 'Pearls');
    await tester.tap(button('Add add-on').last);
    await pumpUntilFound(tester, find.text('Pearls added to the add-ons.'));
    expect(find.text('+₱15.00'), findsOneWidget);
    expect(find.text('Not offered on any item yet'), findsOneWidget);

    // --- Oat milk now costs ₱40. ---
    await tester.tap(find.text('Oat milk'));
    await tester.pumpAndSettle();
    expect(find.text('Edit add-on'), findsOneWidget);
    await tester.enterText(field(1), '40');
    await tester.tap(button('Save changes'));
    await pumpUntilFound(tester, find.text('Oat milk saved.'));
    expect(find.text('+₱40.00'), findsNWidgets(2)); // with Extra shot

    // --- Delete Vanilla syrup. ---
    await tester.tap(find.text('Vanilla syrup'));
    await tester.pumpAndSettle();
    await tester.tap(button('Delete'));
    await tester.pumpAndSettle();
    expect(find.textContaining('the 9 items offering it'), findsOneWidget);
    await tester.tap(find.text('Delete add-on'));
    await pumpUntilFound(tester, find.text('Vanilla syrup deleted.'));
    expect(find.text('Vanilla syrup'), findsNothing);

    // --- Ordering a latte shows the new prices. ---
    await goTo(tester, 'Order');
    await tester.tap(find.text('Café Latte'));
    await tester.pumpAndSettle();
    expect(find.text('Oat milk +₱40'), findsOneWidget);
    expect(find.text('Vanilla syrup +₱25'), findsNothing);
  });

  testWidgets('An old "Add-ons" category moves to the add-on list', (
    WidgetTester tester,
  ) async {
    // Like a tablet upgraded from version 2: add-ons sold as items.
    await tester.runAsync(() async {
      final old = await db.addCategory('Add-ons');
      await db.addMenuItem(
        MenuItem(
          id: '',
          name: 'Nata',
          categoryId: old.id,
          sizes: const [MenuSize(name: '', price: 1500)],
        ),
      );
    });
    await openApp(tester);
    await unlockMenu(tester);

    expect(find.textContaining('from an older version'), findsOneWidget);
    await tester.tap(find.text('Move to add-ons'));
    await tester.pumpAndSettle();
    expect(find.text('Move 1 item to the add-on list?'), findsOneWidget);
    await tester.tap(find.widgetWithText(AppButton, 'Move to add-ons').last);
    await pumpUntilFound(tester, find.textContaining('1 add-on moved.'));

    // Now in the Add-ons list; the old category is gone.
    expect(find.text('5 add-ons · drag to reorder'), findsOneWidget);
    expect(find.text('Nata'), findsOneWidget);
    expect(find.text('+₱15.00'), findsOneWidget);
    expect(find.widgetWithText(CategoryListTile, 'Add-ons'), findsOneWidget);
    expect(find.textContaining('from an older version'), findsNothing);
  });

  /// Adds 2 × Café Latte (₱140) + 1 × Ensaymada (₱65) = ₱345.00, then
  /// presses Charge to open the payment dialog.
  Future<void> addOrderAndCharge(WidgetTester tester) async {
    await addItem(tester, 'Café Latte');
    await addItem(tester, 'Café Latte');
    await addItem(tester, 'Ensaymada');
    await tester.pump();
    await tester.tap(find.text('Charge ₱345.00'));
    await tester.pumpAndSettle();
    expect(find.text('Payment'), findsOneWidget);
  }

  /// Text inside the payment dialog only. Some amounts also appear behind
  /// it, e.g. ₱155.00 is the Mocha's price on the menu.
  Finder inDialog(String text) => find.descendant(
    of: find.byType(PaymentDialog),
    matching: find.text(text),
  );

  /// Text on the Order complete screen only (the payment dialog may still
  /// be fading out above it, and the menu prices are behind it).
  Finder inComplete(String text) => find.descendant(
    of: find.byType(OrderCompleteScreen),
    matching: find.text(text),
  );

  /// The dialog's "Confirm payment" button.
  Finder confirmButton() => find.widgetWithText(AppButton, 'Confirm payment');

  bool isConfirmEnabled(WidgetTester tester) =>
      tester.widget<AppButton>(confirmButton()).onPressed != null;

  /// The text box of the labelled field [label] in the payment dialog.
  Finder field(String label) => find.descendant(
    of: find.widgetWithText(AppTextField, label),
    matching: find.byType(TextField),
  );

  /// Taps keys on the payment dialog's number keypad, in order.
  /// "⌫" is backspace, "Clear" is a long-press on backspace; anything else
  /// is the key's label ("5", "00").
  Future<void> tapKeys(WidgetTester tester, List<String> keys) async {
    final backspace = find.byIcon(Icons.backspace_outlined);
    for (final key in keys) {
      if (key == 'Clear') {
        await tester.longPress(backspace);
      } else {
        await tester.tap(
          key == '⌫'
              ? backspace
              : find.descendant(
                  of: find.byType(NumberKeypad),
                  matching: find.text(key),
                ),
        );
      }
      await tester.pump();
    }
  }

  testWidgets('Keypad: type, backspace, clear, quick buttons', (
    WidgetTester tester,
  ) async {
    await openApp(tester);
    await addOrderAndCharge(tester);

    // The cash display starts empty; there's no text field for cash, so
    // the Android keyboard never opens.
    expect(inDialog('₱0.00'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(PaymentDialog),
        matching: find.byType(TextField),
      ),
      findsNothing,
    );

    // Digits add to the end, like a calculator: 5, 00 → ₱500.
    await tapKeys(tester, ['5', '00']);
    expect(inDialog('₱500.00'), findsOneWidget);
    expect(inDialog('₱155.00'), findsOneWidget); // change

    // Backspace removes the last digit: ₱500 → ₱50 → ₱5 → empty.
    await tapKeys(tester, ['⌫']);
    expect(inDialog('₱50.00'), findsOneWidget);
    expect(find.text('Short by'), findsOneWidget);
    await tapKeys(tester, ['⌫', '⌫']);
    expect(inDialog('₱0.00'), findsOneWidget);
    expect(find.text('Enter the cash received.'), findsOneWidget);

    // Clear empties it in one tap.
    await tapKeys(tester, ['1', '2', '3', 'Clear']);
    expect(inDialog('₱0.00'), findsOneWidget);

    // After a quick button, typing starts a new amount: ₱500, then
    // 5-5-0 gives ₱550 (not ₱500,550).
    await tester.tap(find.text('₱500'));
    await tester.pump();
    await tapKeys(tester, ['5', '5', '0']);
    expect(inDialog('₱550.00'), findsOneWidget);
    expect(inDialog('₱205.00'), findsOneWidget); // change

    // Backspace right after a quick button clears it.
    await tester.tap(find.text('Exact'));
    await tester.pump();
    expect(inDialog('₱345.00'), findsWidgets); // cash display + total due
    await tapKeys(tester, ['⌫']);
    expect(inDialog('₱0.00'), findsOneWidget);

    // At most 7 digits (₱9,999,999); extra keys are ignored.
    await tapKeys(tester, ['9', '9', '9', '9', '9', '9', '9', '9', '00']);
    expect(inDialog('₱9,999,999.00'), findsOneWidget);
  });

  testWidgets('Order complete: shows the receipt preview beside the summary', (
    WidgetTester tester,
  ) async {
    await openApp(tester);
    await addOrderAndCharge(tester);

    await tester.tap(find.text('₱500'));
    await tester.pump();
    await tester.tap(confirmButton());
    await pumpUntilFound(tester, find.text('Order #1 complete'));

    // The receipt is on screen right away, no extra tap needed.
    expect(find.text('Receipt preview · 58mm'), findsOneWidget);

    // Print receipt is shown but disabled until printing (phase 7).
    final printButton = find.widgetWithText(AppButton, 'Print receipt');
    expect(tester.widget<AppButton>(printButton).onPressed, isNull);

    // The preview shows exactly the formatter's text.
    final receiptText = tester.widget<Text>(
      find.descendant(
        of: find.byType(ReceiptPaper),
        matching: find.byType(Text),
      ),
    );
    final lines = receiptText.data!.split('\n');
    expect(lines, contains('Café Latte (Regular)'));
    expect(lines, contains('  2 x 140.00              280.00'));
    expect(lines, contains('TOTAL                     345.00'));
    expect(lines, contains('Cash received             500.00'));
    expect(lines, contains('Change                    155.00'));
    // Who rang it up (the signed-in cashier).
    expect(lines, contains('Cashier                      Ana'));
    expect(lines, contains(' THIS IS AN ORDER SLIP, NOT AN'));
  });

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
    final button100 = find.widgetWithText(AppButton, '₱100');
    expect(tester.widget<AppButton>(button100).onPressed, isNull);

    // Typing too little on the keypad shows how much is missing.
    await tapKeys(tester, ['3', '00']);
    expect(inDialog('₱300.00'), findsOneWidget);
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
    expect(inComplete('Change due'), findsOneWidget);
    expect(inComplete('₱155.00'), findsOneWidget);
    expect(inComplete('Total paid'), findsOneWidget);
    expect(inComplete('₱345.00'), findsOneWidget);
    expect(inComplete('Cash received'), findsOneWidget);
    expect(inComplete('₱500.00'), findsOneWidget);
    expect(find.textContaining('Paid with cash · '), findsOneWidget);

    // Saved with the payment details (real work, so use runAsync).
    final sale = (await tester.runAsync(() => db.getSale(1)))!;
    expect(sale.subtotal, 34500);
    expect(sale.total, 34500);
    expect(sale.items.length, 2);
    expect(sale.items[0].name, 'Café Latte');
    expect(sale.items[0].quantity, 2);
    expect(sale.items[0].sizeName, 'Regular'); // + adds the first size
    expect(sale.items[1].sizeName, isNull); // Ensaymada has one size
    expect(sale.payment!.method, PaymentMethod.cash);
    expect(sale.payment!.cashReceived, 50000);
    expect(sale.payment!.changeAmount, 15500);
    expect(sale.discount, isNull);

    // New order → back to an empty cart.
    await tester.tap(find.widgetWithText(AppButton, 'New order'));
    await tester.pumpAndSettle();
    expect(find.text('Charge ₱0.00'), findsOneWidget);
  });

  testWidgets('Senior discount with GCash payment', (
    WidgetTester tester,
  ) async {
    await openApp(tester);
    await addOrderAndCharge(tester);

    // Turn on the discount: 20% of ₱345.00 = ₱69.00 → ₱276.00 due.
    await tester.tap(find.text('Senior / PWD discount'));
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

    await tester.enterText(field('Customer name'), '  Lola Remedios ');
    await tester.enterText(field('Senior Citizen ID number'), 'SC-12345');
    await tester.enterText(
      field('GCash reference no. (optional)'),
      '1029384756',
    );
    await tester.pump();
    expect(isConfirmEnabled(tester), isTrue);

    await tester.tap(confirmButton());
    await pumpUntilFound(tester, find.text('Order #1 complete'));
    // GCash has no change, so the big number is what was paid.
    expect(inComplete('Change due'), findsNothing);
    expect(inComplete('Total paid'), findsOneWidget);
    expect(inComplete('₱276.00'), findsOneWidget);
    expect(inComplete('1029384756'), findsOneWidget); // reference no.
    expect(
      find.textContaining(
        RegExp(r'^Paid with GCash · .+ · Senior discount applied$'),
      ),
      findsOneWidget,
    );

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

  testWidgets('Sizes and add-ons: pick, merge, edit, pay, receipt', (
    WidgetTester tester,
  ) async {
    await openApp(tester);

    // Café Latte has sizes and add-ons, so the picker opens, with Regular
    // already chosen.
    await tester.tap(find.text('Café Latte'));
    await tester.pumpAndSettle();
    expect(find.text('Add to order · ₱140.00'), findsOneWidget);

    // Cancel adds nothing.
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Charge ₱0.00'), findsOneWidget);

    // Large (₱160) + Oat milk (₱35) = ₱195.00.
    await tester.tap(find.text('Café Latte'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Large ₱160'));
    await tester.tap(find.text('Oat milk +₱35'));
    await tester.pump();
    expect(find.text('Add to order · ₱195.00'), findsOneWidget);
    await tester.tap(addToOrderButton());
    await tester.pumpAndSettle();
    expect(find.text('Large · Oat milk +₱35'), findsOneWidget);
    expect(find.text('₱195.00 each'), findsOneWidget);
    expect(find.text('Charge ₱195.00'), findsOneWidget);

    // A plain Regular is a separate line.
    await addItem(tester, 'Café Latte');
    expect(find.text('Charge ₱335.00'), findsOneWidget);
    expect(find.text('×2'), findsOneWidget); // tile badge counts both

    // Editing the Regular line to Large + Oat milk merges the two lines.
    final editButtons = find.bySemanticsLabel('Edit Café Latte');
    expect(editButtons, findsNWidgets(2));
    await tester.tap(editButtons.last);
    await tester.pumpAndSettle();
    expect(find.text('Update · ₱140.00'), findsOneWidget);
    await tester.tap(find.text('Large ₱160'));
    await tester.tap(find.text('Oat milk +₱35'));
    await tester.pump();
    await tester.tap(find.text('Update · ₱195.00'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Edit Café Latte'), findsOneWidget);
    expect(find.text('Charge ₱390.00'), findsOneWidget); // 2 × ₱195

    // Ensaymada has one size and a free add-on (Warmed): no size choice,
    // and the add-on shows without a price.
    await addItem(tester, 'Ensaymada');
    expect(find.text('Charge ₱455.00'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Edit Ensaymada'));
    await tester.pumpAndSettle();
    expect(find.text('Size'), findsNothing);
    await tester.tap(find.text('Warmed'));
    await tester.pump();
    await tester.tap(find.text('Update · ₱65.00'));
    await tester.pumpAndSettle();
    expect(find.text('Warmed'), findsOneWidget); // its cart line
    expect(find.text('Charge ₱455.00'), findsOneWidget);

    // Pay; the sale keeps the size and add-ons, and so does the receipt.
    await tester.tap(find.text('Charge ₱455.00'));
    await tester.pumpAndSettle();
    expect(inDialog('Large · Oat milk +₱35'), findsOneWidget);
    await tester.tap(find.text('Exact'));
    await tester.pump();
    await tester.tap(confirmButton());
    await pumpUntilFound(tester, find.text('Order #1 complete'));

    final sale = (await tester.runAsync(() => db.getSale(1)))!;
    final latte = sale.items.first;
    expect(latte.sizeName, 'Large');
    expect(latte.addOns.single.name, 'Oat milk');
    expect(latte.addOns.single.price, 3500);
    expect(latte.unitPrice, 19500);
    expect(latte.quantity, 2);

    final receiptText = tester.widget<Text>(
      find.descendant(
        of: find.byType(ReceiptPaper),
        matching: find.byType(Text),
      ),
    );
    final lines = receiptText.data!.split('\n');
    expect(lines, contains('Café Latte (Large)'));
    expect(lines, contains('  + Oat milk'));
    expect(lines, contains('  2 x 195.00              390.00'));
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

  group('Sales history', () {
    /// "Now" for these tests: Monday, Dec 7, 2026, 3 PM.
    final now = DateTime(2026, 12, 7, 15);

    setUp(() {
      db = DatabaseService(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
        clock: () => now,
      );
    });

    /// Saves a sale on the real clock (database work can't finish on the
    /// test's fake clock).
    Future<int> addSale(
      WidgetTester tester,
      DateTime at,
      int total, {
      PaymentMethod method = PaymentMethod.cash,
      String? seniorName,
      int quantity = 1,
    }) async {
      final id = await tester.runAsync(
        () => db.insertSale(
          Sale(
            createdAt: at,
            subtotal: total,
            total: total,
            items: [
              SaleItem(
                menuItemId: 'cof-latte',
                name: 'Café Latte',
                unitPrice: total ~/ quantity,
                quantity: quantity,
              ),
            ],
            payment: method == PaymentMethod.cash
                ? Payment.cash(cashReceived: total, changeAmount: 0)
                : const Payment.gcash(),
            discount: seniorName == null
                ? null
                : Discount(
                    type: DiscountType.seniorCitizen,
                    amount: 0,
                    customerName: seniorName,
                    idNumber: 'SC-1',
                  ),
          ),
        ),
      );
      return id!;
    }

    Future<void> reverse(WidgetTester tester, int id, ReversalType type) =>
        tester.runAsync(
          () => db.reverseSale(
            saleId: id,
            type: type,
            reason: ReversalReason.wrongItem,
          ),
        );

    /// Like pumpUntilFound, but waits for [finder] to disappear.
    Future<void> pumpUntilGone(WidgetTester tester, Finder finder) async {
      for (var i = 0; i < 100 && finder.evaluate().isNotEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      expect(finder, findsNothing);
    }

    Future<void> search(WidgetTester tester, String text) async {
      await tester.enterText(
        find.descendant(
          of: find.byType(SearchField),
          matching: find.byType(TextField),
        ),
        text,
      );
      // The search waits 300 ms after the last keystroke.
      await tester.pump(const Duration(milliseconds: 300));
    }

    Future<void> pickPayment(WidgetTester tester, String label) async {
      await tester.tap(find.byKey(const ValueKey('payment-filter')));
      await tester.pumpAndSettle();
      // The open menu is drawn on top, so its item is the last match.
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    testWidgets('list, summary, payment filter, search, yesterday', (
      WidgetTester tester,
    ) async {
      await addSale(
        tester,
        DateTime(2026, 12, 7, 9),
        50000,
        seniorName: 'Juan dela Cruz',
        quantity: 2,
      );
      final voided = await addSale(
        tester,
        DateTime(2026, 12, 7, 10, 18),
        14000,
      );
      await addSale(
        tester,
        DateTime(2026, 12, 7, 10, 31),
        30000,
        method: PaymentMethod.gcash,
      );
      await addSale(tester, DateTime(2026, 12, 6, 18), 6500); // yesterday
      final refunded = await addSale(tester, DateTime(2026, 12, 7, 11), 22500);
      await reverse(tester, voided, ReversalType.voidSale);
      await reverse(tester, refunded, ReversalType.refund);

      await openApp(tester);
      await goTo(tester, 'History');
      await pumpUntilFound(tester, find.text('#0001'));

      // Today: voided and refunded are listed but not in the total.
      expect(
        find.text('Today · 2 orders · ₱800.00 · 1 voided · 1 refunded'),
        findsOneWidget,
      );
      for (final order in ['#0001', '#0002', '#0003', '#0005']) {
        expect(find.text(order), findsOneWidget);
      }
      expect(find.text('#0004'), findsNothing); // yesterday's
      expect(find.text('Senior'), findsOneWidget);
      expect(find.text('Voided'), findsOneWidget);
      expect(find.text('Refunded'), findsOneWidget);
      expect(find.text('Paid'), findsNWidgets(2));

      // Newest first.
      final top = tester.getTopLeft(find.text('#0005')).dy;
      final bottom = tester.getTopLeft(find.text('#0001')).dy;
      expect(top, lessThan(bottom));

      // The voided total is struck through; the refunded one isn't.
      final voidedTotal = tester.widget<Text>(find.text('₱140.00'));
      expect(voidedTotal.style!.decoration, TextDecoration.lineThrough);
      final refundedTotal = tester.widget<Text>(find.text('₱225.00'));
      expect(
        refundedTotal.style!.decoration,
        isNot(TextDecoration.lineThrough),
      );

      // Tapping a row selects it and opens it in the detail panel.
      await tester.tap(find.text('#0003'));
      await pumpUntilFound(tester, find.text('Order #0003'));
      SalesTableRow rowOf(String order) => tester.widget<SalesTableRow>(
        find.ancestor(
          of: find.text(order),
          matching: find.byType(SalesTableRow),
        ),
      );
      expect(rowOf('#0003').isSelected, isTrue);
      expect(rowOf('#0001').isSelected, isFalse);

      // GCash only.
      await pickPayment(tester, 'GCash');
      await pumpUntilGone(tester, find.text('#0001'));
      expect(find.text('#0003'), findsOneWidget);
      expect(find.text('Today · 1 order · ₱300.00'), findsOneWidget);
      await pickPayment(tester, 'All payments');
      await pumpUntilFound(tester, find.text('#0001'));

      // Search by name, then by order number.
      await search(tester, 'juan');
      await pumpUntilGone(tester, find.text('#0002'));
      expect(find.text('#0001'), findsOneWidget);
      await search(tester, '#0002');
      await pumpUntilGone(tester, find.text('#0001'));
      // Looked for in the table only: the search box shows "#0002" too.
      expect(
        find.descendant(
          of: find.byType(SalesTableRow),
          matching: find.text('#0002'),
        ),
        findsOneWidget,
      );
      await search(tester, 'nobody');
      await pumpUntilFound(tester, find.text('No orders found'));
      await search(tester, '');
      await pumpUntilFound(tester, find.text('#0001'));

      // Yesterday.
      await tester.tap(find.text('Yesterday'));
      await tester.pump();
      await pumpUntilFound(tester, find.text('#0004'));
      expect(find.text('#0001'), findsNothing);
      expect(find.text('Yesterday · 1 order · ₱65.00'), findsOneWidget);

      // A new sale shows up without leaving the screen.
      await addSale(tester, DateTime(2026, 12, 6, 19), 10000);
      await pumpUntilFound(tester, find.text('#0006'));
      expect(find.text('Yesterday · 2 orders · ₱165.00'), findsOneWidget);
    });

    testWidgets('detail panel and receipt preview', (
      WidgetTester tester,
    ) async {
      // #0001: cash, Senior discount, sizes and add-ons.
      await tester.runAsync(
        () => db.insertSale(
          Sale(
            createdAt: DateTime(2026, 12, 7, 9),
            subtotal: 62500,
            total: 50000,
            items: const [
              SaleItem(
                menuItemId: 'spanish',
                name: 'Spanish Latte',
                sizeName: 'Large',
                unitPrice: 18000,
                quantity: 2,
              ),
              SaleItem(
                menuItemId: 'matcha',
                name: 'Matcha Latte',
                addOns: [SaleAddOn(name: 'Oat milk', price: 3500)],
                unitPrice: 20000,
                quantity: 1,
              ),
              SaleItem(
                menuItemId: 'ensaymada',
                name: 'Ensaymada',
                unitPrice: 6500,
                quantity: 1,
              ),
            ],
            payment: const Payment.cash(
              cashReceived: 100000,
              changeAmount: 50000,
            ),
            discount: const Discount(
              type: DiscountType.seniorCitizen,
              amount: 12500,
              customerName: 'Juan Dela Cruz',
              idNumber: 'OSCA 12345',
            ),
          ),
        ),
      );
      // #0002: GCash, voided with a typed reason.
      await addSale(
        tester,
        DateTime(2026, 12, 7, 10),
        14000,
        method: PaymentMethod.gcash,
      );
      await tester.runAsync(
        () => db.reverseSale(
          saleId: 2,
          type: ReversalType.voidSale,
          reason: ReversalReason.other,
          note: 'Customer left',
        ),
      );

      await openApp(tester);
      await goTo(tester, 'History');
      await pumpUntilFound(tester, find.text('#0001'));
      expect(find.text('Tap an order to see its details.'), findsOneWidget);

      // ----- A paid order -----
      await tester.tap(find.text('#0001'));
      await pumpUntilFound(tester, find.text('Order #0001'));
      expect(find.text('Dec 7, 2026 · 9:00 AM'), findsOneWidget);
      expect(find.text('Cashier'), findsOneWidget);
      expect(find.text('2× Spanish Latte'), findsOneWidget);
      expect(find.text('Large'), findsOneWidget);
      expect(find.text('1× Matcha Latte'), findsOneWidget);
      expect(find.text('Oat milk +₱35'), findsOneWidget);
      expect(find.text('1× Ensaymada'), findsOneWidget);
      expect(find.text('₱625.00'), findsOneWidget); // subtotal
      expect(find.text('Senior discount (20%)'), findsOneWidget);
      expect(find.text('−₱125.00'), findsOneWidget);
      expect(find.text('Cash received'), findsOneWidget);
      expect(find.text('₱1,000.00'), findsOneWidget);
      // A long order scrolls inside the panel.
      await tester.scrollUntilVisible(
        find.text('Juan Dela Cruz · OSCA 12345'),
        100,
        scrollable: find.descendant(
          of: find.byType(SaleDetailPanel),
          matching: find.byType(Scrollable),
        ),
      );

      // Refund and Void are there for a paid order (see the void and
      // refund test for what they do).
      AppButton button(String label) =>
          tester.widget<AppButton>(find.widgetWithText(AppButton, label));
      expect(button('Refund').onPressed, isNotNull);
      expect(button('Void order').onPressed, isNotNull);
      expect(
        find.text('Void and refund need the owner PIN and a reason.'),
        findsOneWidget,
      );

      // View receipt opens the 58mm preview.
      await tester.tap(find.text('View receipt'));
      await tester.pumpAndSettle();
      final paper = tester.widget<ReceiptPaper>(find.byType(ReceiptPaper));
      expect(paper.text, contains('Spanish Latte'));
      expect(paper.text, contains('Juan Dela Cruz'));
      expect(find.textContaining('reference only'), findsNothing);
      await tester.tap(find.byIcon(Icons.close).last);
      await tester.pumpAndSettle();
      expect(find.byType(ReceiptPaper), findsNothing);

      // ----- A voided order -----
      await tester.tap(find.text('#0002'));
      await pumpUntilFound(tester, find.text('Order #0002'));
      expect(find.text('GCash ref.'), findsOneWidget);
      expect(find.text('Other: Customer left'), findsOneWidget);
      expect(find.text('Dec 7, 2026 · 3:00 PM'), findsOneWidget); // when
      expect(find.text('Owner'), findsOneWidget); // by whom
      expect(find.text('Amount voided'), findsOneWidget);
      // It can't be voided or refunded again.
      expect(find.text('Void order'), findsNothing);
      expect(find.text('Refund'), findsNothing);

      await tester.tap(find.text('View receipt'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'This order was voided. Its receipt is shown for reference only.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.byIcon(Icons.close).last);
      await tester.pumpAndSettle();

      // ----- The open order changes elsewhere: the panel follows -----
      await tester.tap(find.text('#0001'));
      await pumpUntilFound(tester, find.text('Order #0001'));
      await tester.runAsync(
        () => db.reverseSale(
          saleId: 1,
          type: ReversalType.refund,
          reason: ReversalReason.customerChangedMind,
        ),
      );
      await pumpUntilFound(tester, find.text('Cash returned'));
      expect(find.text('Customer changed mind'), findsOneWidget);
    });

    testWidgets('void and refund: reason, amount, owner PIN, once only', (
      WidgetTester tester,
    ) async {
      // Two paid orders were made today. (openApp adds the owner, PIN
      // 2468, and signs in cashier Ana.)
      final cash = await addSale(tester, DateTime(2026, 12, 7, 9), 50000);
      final gcash = await addSale(
        tester,
        DateTime(2026, 12, 7, 10),
        30000,
        method: PaymentMethod.gcash,
      );

      /// Types on the PIN keypad only (digits also appear in the table).
      Future<void> typeOnKeypad(String pin) async {
        for (final digit in pin.split('')) {
          await tester.tap(
            find.descendant(
              of: find.byType(NumberKeypad),
              matching: find.text(digit),
            ),
          );
        }
        await tester.pump();
      }

      AppButton button(String label) =>
          tester.widget<AppButton>(find.widgetWithText(AppButton, label));

      await openApp(tester);
      await goTo(tester, 'History');
      await pumpUntilFound(tester, find.text('#0001'));
      expect(find.text('Today · 2 orders · ₱800.00'), findsOneWidget);

      // ----- Refund the cash order -----
      await tester.tap(find.text('#0001'));
      await pumpUntilFound(tester, find.text('Order #0001'));
      await tester.tap(find.text('Refund'));
      await tester.pumpAndSettle();
      expect(find.text('Refund order #0001'), findsOneWidget);
      expect(find.text('Return ₱500.00 to the customer'), findsOneWidget);

      // A reason is needed; "Other" also needs a note.
      expect(button('Refund ₱500.00').onPressed, isNull);
      await tester.tap(find.text('Other'));
      await tester.pump();
      expect(button('Refund ₱500.00').onPressed, isNull);
      await tester.enterText(
        find.widgetWithText(AppTextField, 'What happened?'),
        'Drink was too sweet',
      );
      await tester.pump();
      expect(button('Refund ₱500.00').onPressed, isNotNull);
      await tester.tap(find.text('Refund ₱500.00'));
      await tester.pumpAndSettle();

      // The owner PIN approves it. A wrong PIN is refused.
      await pumpUntilFound(tester, find.text('Enter owner PIN'));
      expect(
        find.text('Approve refund of order #0001 · ₱500.00'),
        findsOneWidget,
      );
      await typeOnKeypad('1111');
      await tester.tap(find.text('Approve'));
      await pumpUntilFound(tester, find.text('Wrong PIN. Try again.'));
      expect(
        (await tester.runAsync(() => db.getSale(cash)))!.status,
        SaleStatus.paid,
      );
      await typeOnKeypad('2468');
      await tester.tap(find.text('Approve'));
      await pumpUntilFound(tester, find.text('Cash returned'));

      expect(
        find.text('Order #0001 refunded. Return ₱500.00 to the customer.'),
        findsOneWidget,
      );
      expect(find.text('Other: Drink was too sweet'), findsOneWidget);
      // Once only: no more Refund / Void for this order.
      expect(find.text('Void order'), findsNothing);
      await pumpUntilFound(
        tester,
        find.text('Today · 1 order · ₱300.00 · 1 refunded'),
      );

      // ----- Void the GCash order: cancelling changes nothing -----
      await tester.tap(find.text('#0002'));
      await pumpUntilFound(tester, find.text('Order #0002'));
      await tester.tap(find.text('Void order'));
      await tester.pumpAndSettle();
      expect(find.text('₱300.00 will be voided'), findsOneWidget);
      await tester.tap(find.text('Duplicate order'));
      await tester.pump();
      await tester.tap(find.text('Void ₱300.00'));
      await tester.pumpAndSettle();
      await pumpUntilFound(tester, find.text('Enter owner PIN'));
      // Closing the PIN dialog cancels.
      await tester.tap(find.bySemanticsLabel('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Enter owner PIN'), findsNothing);
      expect(
        (await tester.runAsync(() => db.getSale(gcash)))!.status,
        SaleStatus.paid,
      );

      // Now for real.
      await tester.tap(find.text('Void order'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Duplicate order'));
      await tester.pump();
      await tester.tap(find.text('Void ₱300.00'));
      await tester.pumpAndSettle();
      await pumpUntilFound(tester, find.text('Enter owner PIN'));
      await typeOnKeypad('2468');
      await tester.tap(find.text('Approve'));
      await pumpUntilFound(tester, find.text('Amount voided'));
      expect(find.text('Order #0002 voided.'), findsOneWidget);
      await pumpUntilFound(
        tester,
        find.text('Today · 0 orders · ₱0.00 · 1 voided · 1 refunded'),
      );

      // ----- What was saved -----
      final refunded = (await tester.runAsync(() => db.getSale(cash)))!;
      expect(refunded.status, SaleStatus.refunded);
      expect(refunded.reversal!.reason, ReversalReason.other);
      expect(refunded.reversal!.note, 'Drink was too sweet');
      expect(refunded.reversal!.amount, 50000);
      expect(refunded.total, 50000); // the sale itself is unchanged
      final voided = (await tester.runAsync(() => db.getSale(gcash)))!;
      expect(voided.reversal!.type, ReversalType.voidSale);
      expect(voided.reversal!.reason, ReversalReason.duplicateOrder);
      // Recorded with whoever was signed in.
      expect(voided.reversal!.cashierName, 'Ana');
      expect(refunded.reversal!.cashierName, 'Ana');

      final log = (await tester.runAsync(
        () => db.getAuditLog(from: DateTime(2000), to: DateTime(2100)),
      ))!;
      final oldestFirst = [
        for (final e in log.reversed) (e.action, e.actor, e.details),
      ];
      expect(oldestFirst, [
        (AuditAction.ownerPinSet, AuditActor.owner, 'Maria'),
        (AuditAction.staffAdded, AuditActor.owner, 'Ana'),
        (
          AuditAction.pinFailed,
          AuditActor.cashier,
          'Refund order #0001: Attempt 1 of 5',
        ),
        (
          AuditAction.saleRefunded,
          AuditActor.owner,
          'Order #1, ₱500.00: Other: Drink was too sweet',
        ),
        (
          AuditAction.saleVoided,
          AuditActor.owner,
          'Order #2, ₱300.00: Duplicate order',
        ),
      ]);
    });

    testWidgets('activity log: owner PIN, list, date filter', (
      WidgetTester tester,
    ) async {
      // A clock this test moves, to write entries on different days.
      var clock = DateTime(2026, 12, 6, 18);
      db = DatabaseService(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
        clock: () => clock,
      );
      await tester.runAsync(() async {
        await db.addAuditEntry(
          AuditAction.itemAdded,
          actor: AuditActor.owner,
          details: 'Ube Latte: Regular ₱150.00',
        );
        clock = DateTime(2026, 12, 7, 9);
        await db.addAuditEntry(
          AuditAction.priceChanged,
          actor: AuditActor.owner,
          details: 'Café Latte: Regular ₱140.00 → ₱150.00',
        );
        clock = DateTime(2026, 12, 7, 15);
      });

      await openApp(tester);
      await goTo(tester, 'History');
      await pumpUntilFound(tester, find.text('No orders found'));

      // Closing the PIN dialog doesn't open the log.
      await tester.tap(find.text('Activity log'));
      await tester.pumpAndSettle();
      await pumpUntilFound(
        tester,
        find.text('The activity log is for the owner only.'),
      );
      await tester.tap(find.bySemanticsLabel('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(ActivityLogScreen), findsNothing);

      // With the PIN it opens, showing today, newest first.
      await tester.tap(find.text('Activity log'));
      await tester.pumpAndSettle();
      await pumpUntilFound(tester, find.text('Enter owner PIN'));
      for (final digit in '2468'.split('')) {
        await tester.tap(
          find.descendant(
            of: find.byType(NumberKeypad),
            matching: find.text(digit),
          ),
        );
      }
      await tester.pump();
      await tester.tap(find.text('Open'));
      await pumpUntilFound(tester, find.text('Price changed'));
      // Let the screen finish sliding in.
      await tester.pumpAndSettle();
      expect(find.text('Today · newest first'), findsOneWidget);
      expect(find.text('Owner PIN created'), findsOneWidget);
      expect(
        find.text('Café Latte: Regular ₱140.00 → ₱150.00'),
        findsOneWidget,
      );
      expect(find.text('9:00 AM'), findsOneWidget);
      expect(find.text('Item added'), findsNothing); // yesterday's
      // Newest first: the owner profile (made by openApp at 3:00 PM) is
      // above the price change (9:00 AM).
      expect(
        tester.getTopLeft(find.text('Owner PIN created')).dy,
        lessThan(tester.getTopLeft(find.text('Price changed')).dy),
      );

      // Sales history is still underneath, with its own date filter, so
      // only tap inside the activity log.
      Finder inLog(String text) => find.descendant(
        of: find.byType(ActivityLogScreen),
        matching: find.text(text),
      );
      await tester.tap(inLog('Yesterday'));
      await pumpUntilFound(tester, find.text('Item added'));
      expect(find.text('Price changed'), findsNothing);
      expect(find.text('Ube Latte: Regular ₱150.00'), findsOneWidget);

      // Over several days, each row shows its date. The week starts on
      // Monday (Dec 7), so Sunday's entry is last week's.
      await tester.tap(inLog('This week'));
      await pumpUntilFound(tester, find.text('Price changed'));
      expect(find.text('Dec 7 · 9:00 AM'), findsOneWidget);
      expect(find.text('Item added'), findsNothing);

      // Back to Sales history.
      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(ActivityLogScreen), findsNothing);
      expect(find.text('Sales history'), findsOneWidget);
    });

    testWidgets('loads more orders while scrolling', (
      WidgetTester tester,
    ) async {
      await tester.runAsync(() async {
        for (var i = 0; i < 60; i++) {
          await db.insertSale(
            Sale(
              createdAt: DateTime(2026, 12, 7, 8).add(Duration(minutes: i)),
              subtotal: 10000,
              total: 10000,
              items: const [],
              payment: const Payment.cash(cashReceived: 10000, changeAmount: 0),
            ),
          );
        }
      });

      await openApp(tester);
      await goTo(tester, 'History');
      await pumpUntilFound(tester, find.text('#0060'));
      expect(find.text('Today · 60 orders · ₱6,000.00'), findsOneWidget);

      // Keep scrolling down; the oldest order is on the second page.
      for (var i = 0; i < 20 && find.text('#0001').evaluate().isEmpty; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -1500));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      expect(find.text('#0001'), findsOneWidget);
    });
  });

  group('Settings', () {
    /// Opens Settings as cashier Ana and unlocks it with the owner PIN.
    Future<void> openSettings(WidgetTester tester) async {
      await openApp(tester);
      await goTo(tester, 'Settings');
      await typePin(tester, '2468');
      await tester.tap(find.text('Unlock'));
      await pumpUntilFound(
        tester,
        find.text('Printed at the top of every receipt.'),
      );
      // Owner mode also opened Menu management (hidden behind Settings).
      // Let it finish loading, or its spinner keeps pumpAndSettle busy.
      await pumpUntilFound(
        tester,
        find.byType(MenuItemRow, skipOffstage: false),
      );
    }

    /// The row for [label] in the Settings list on the left. (Section
    /// titles like "Store info" also appear on the right.)
    Finder navRow(String label) => find.widgetWithText(SettingsNavTile, label);

    /// Taps a section in the Settings list on the left.
    Future<void> openSection(WidgetTester tester, String label) async {
      await tester.tap(navRow(label));
      await tester.pumpAndSettle();
    }

    Future<void> save(WidgetTester tester, String message) async {
      await tester.tap(find.text('Save changes'));
      await pumpUntilFound(tester, find.text(message));
    }

    String preview(WidgetTester tester) =>
        tester.widget<ReceiptPaper>(find.byType(ReceiptPaper)).text;

    testWidgets('sections on the left; Store info checks and saves', (
      WidgetTester tester,
    ) async {
      await openSettings(tester);

      // Every section is listed; Store info is open, nothing to save yet.
      for (final label in [
        'Store info',
        'Receipt',
        'Discounts & VAT',
        'Staff & PINs',
        'Backup & restore',
        'Printer',
        'Activity log',
        'About',
      ]) {
        expect(navRow(label), findsOneWidget);
      }
      expect(find.text('Owner mode'), findsOneWidget);
      expect(buttonLabelled(tester, 'Save changes').onPressed, isNull);

      // The name is required, and a TIN needs 9, 12 or 14 digits.
      await tester.enterText(field('Store name'), '  ');
      await tester.enterText(field('TIN (optional)'), '123-456');
      await tester.pump();
      expect(find.text('Unsaved changes'), findsOneWidget);
      await tester.tap(find.text('Save changes'));
      await tester.pump();
      expect(find.text('Enter the store name.'), findsOneWidget);
      expect(
        find.text('A TIN has 9 digits, or 12 or 14 with the branch code.'),
        findsOneWidget,
      );
      expect(settings.current, AppSettings.defaults);

      await tester.enterText(field('Store name'), 'Kape Kanto');
      await tester.enterText(field('TIN (optional)'), '123-456-789-000');
      await tester.pump();
      expect(find.text('Enter the store name.'), findsNothing);
      await save(tester, 'Store info saved.');
      expect(settings.current.store.name, 'Kape Kanto');
      expect(settings.current.store.tin, '123-456-789-000');
      expect(find.text('All changes saved'), findsOneWidget);

      // Leaving with unsaved changes asks first.
      await tester.enterText(field('Contact number'), '0917 000 0000');
      await tester.pump();
      await openSection(tester, 'Receipt');
      expect(find.text('Discard changes?'), findsOneWidget);
      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();
      expect(find.text('Printed at the top of every receipt.'), findsOneWidget);

      // (The save bar has a Discard button too; tap the dialog's.)
      await openSection(tester, 'Receipt');
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Discard'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Footer message'), findsOneWidget);
      expect(settings.current.store.contact, isNot('0917 000 0000'));

      // The change is in the activity log, with old and new values.
      final log = await tester.runAsync(
        () => db.getAuditLog(from: DateTime(2000), to: DateTime(2100)),
      );
      final entry = log!.singleWhere(
        (e) => e.action == AuditAction.settingsChanged,
      );
      expect(entry.details, contains('"Your Store Name" → "Kape Kanto"'));
    });

    testWidgets('Receipt: live preview, then save', (
      WidgetTester tester,
    ) async {
      await openSettings(tester);
      await openSection(tester, 'Receipt');

      // The preview uses the saved store details and the 58mm width.
      expect(find.text('Receipt preview · 58mm'), findsOneWidget);
      expect(preview(tester), contains('Your Store Name'));
      expect(preview(tester), contains('123 Sample St.'));
      expect(preview(tester), contains('-' * 32));

      // Every change shows in the preview right away, before saving.
      await tester.enterText(field('Footer message'), 'Salamat po!');
      await tester.tap(find.text('Store address'));
      await tester.tap(find.text('80mm'));
      await tester.pump();
      expect(find.text('Receipt preview · 80mm'), findsOneWidget);
      expect(preview(tester), contains('Salamat po!'));
      expect(preview(tester), isNot(contains('123 Sample St.')));
      expect(preview(tester), contains('-' * 48));
      expect(settings.current.receipt, AppSettings.defaults.receipt);

      // Discard puts the saved choices back.
      await tester.tap(find.text('Discard'));
      await tester.pump();
      expect(find.text('Receipt preview · 58mm'), findsOneWidget);
      expect(preview(tester), contains('123 Sample St.'));

      await tester.tap(find.text('80mm'));
      await tester.pump();
      await save(tester, 'Receipt settings saved.');
      expect(settings.current.receipt.paperWidth, PaperWidth.mm80);

      // Receipts elsewhere use it too (Order complete after a sale).
      await goTo(tester, 'Order');
      await addItem(tester, 'Ensaymada');
      await tester.tap(find.text('Charge ₱65.00'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Exact'));
      await tester.pump();
      await tester.tap(confirmButton());
      await pumpUntilFound(tester, find.byType(OrderCompleteScreen));
      expect(find.text('Receipt preview · 80mm'), findsOneWidget);
      expect(preview(tester), contains('-' * 48));
    });

    testWidgets('Discounts & VAT: example, save, then a VAT-exempt sale', (
      WidgetTester tester,
    ) async {
      await openSettings(tester);
      await openSection(tester, 'Discounts & VAT');

      // Off by default: a flat 20% (₱100.00 → ₱80.00).
      expect(find.text('Confirm VAT rules with your accountant.'), findsOne);
      expect(find.text('−₱20.00'), findsOneWidget);
      expect(find.text('₱80.00'), findsOneWidget);
      expect(find.text('Less VAT (12%)'), findsNothing);

      // On: VAT out first, then 20% (₱100.00 → ₱71.43), before saving.
      await tester.tap(find.text('VAT-registered business'));
      await tester.pump();
      expect(find.text('Less VAT (12%)'), findsOneWidget);
      expect(find.text('−₱10.71'), findsOneWidget);
      expect(find.text('−₱17.86'), findsOneWidget);
      expect(find.text('₱71.43'), findsOneWidget);
      expect(settings.current.vatRegistered, isFalse);

      await save(tester, 'Discount settings saved.');
      expect(settings.current.vatRegistered, isTrue);
      final log = await tester.runAsync(
        () => db.getAuditLog(from: DateTime(2000), to: DateTime(2100)),
      );
      expect(log!.map((e) => e.details), contains('VAT-registered: off → on'));

      // A Senior discount on ₱345.00 is now VAT-exempt:
      // VAT ₱36.96, 20% ₱61.61, customer pays ₱246.43.
      await goTo(tester, 'Order');
      await addOrderAndCharge(tester);
      await tester.tap(find.text('Senior / PWD discount'));
      await tester.pump();
      expect(inDialog('Less VAT (12%)'), findsOneWidget);
      expect(inDialog('−₱36.96'), findsOneWidget);
      expect(inDialog('−₱61.61'), findsOneWidget);
      expect(inDialog('₱246.43'), findsOneWidget);

      await tester.tap(find.text('GCash'));
      await tester.pump();
      await tester.enterText(field('Customer name'), 'Lola Remedios');
      await tester.enterText(field('Senior Citizen ID number'), 'SC-12345');
      await tester.pump();
      await tester.tap(confirmButton());
      await pumpUntilFound(tester, find.text('Order #1 complete'));
      expect(preview(tester), contains('Less VAT 12%              -36.96'));
      expect(preview(tester), contains('Senior Citizen Disc.      -61.61'));

      final sale = (await tester.runAsync(() => db.getSale(1)))!;
      expect(sale.subtotal, 34500);
      expect(sale.discount!.amount, 9857);
      expect(sale.discount!.vatExempt, 3696);
      expect(sale.total, 24643);
    });

    testWidgets('Staff & PINs: add a cashier, rename, turn off', (
      WidgetTester tester,
    ) async {
      await openSettings(tester);
      // Not openSection: the list's loading spinner would keep
      // pumpAndSettle waiting.
      await tester.tap(navRow('Staff & PINs'));
      await pumpUntilFound(tester, find.text('Cashier'));
      expect(find.text('Maria'), findsOneWidget);
      expect(find.text('Owner'), findsOneWidget);
      // Maria has a recovery code, so no banner.
      expect(find.text('Create recovery code'), findsNothing);

      // ----- Add Ben: a name (unique), then a PIN twice -----
      await tester.tap(find.text('Add cashier'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(AppTextField, 'Name'), 'ana');
      await tester.pump();
      await tester.tap(find.text('Next'));
      await pumpUntilFound(tester, find.text('Ana already has a profile.'));
      await tester.enterText(find.widgetWithText(AppTextField, 'Name'), 'Ben');
      await tester.pump();
      await tester.tap(find.text('Next'));
      await pumpUntilFound(tester, find.text('Choose a PIN for Ben'));
      await tester.pumpAndSettle(); // the name dialog finishes closing
      await typePin(tester, '4321');
      await tester.tap(find.text('Next'));
      await tester.pump();
      await typePin(tester, '4321');
      await tester.tap(find.text('Save PIN'));
      await pumpUntilFound(tester, find.text('Ben'));
      await tester.pumpAndSettle();
      expect(find.text('Cashier'), findsNWidgets(2));

      // ----- Rename him (the third Rename button) -----
      await tester.tap(find.text('Rename').at(2));
      await tester.pumpAndSettle();
      expect(find.text('Rename Ben'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(AppTextField, 'Name'),
        'Benjie',
      );
      await tester.pump();
      await tester.tap(find.text('Save'));
      // The list's switch for Benjie shows once the rename is saved.
      final benjieSwitch = find.byWidgetPredicate(
        (w) => w is AppSwitch && w.semanticLabel == 'Benjie active',
      );
      await pumpUntilFound(tester, benjieSwitch);
      await tester.pumpAndSettle();

      // ----- Turn him off: he can't sign in any more -----
      await tester.tap(benjieSwitch);
      await pumpUntilFound(tester, find.text('Cashier · Inactive'));
      final benjie = (await tester.runAsync(() => db.getStaff()))!.last;
      expect(benjie.name, 'Benjie');
      expect(benjie.isActive, isFalse);
      expect(
        (await tester.runAsync(() => staff.activeStaff()))!.map((m) => m.name),
        ['Maria', 'Ana'],
      );
      expect(
        await tester.runAsync(() => staff.signIn(benjie, '4321')),
        PinCheckResult.wrong,
      );
    });

    /// Swaps the test's in-memory database for a real file in a temporary
    /// folder (backups copy the file). Returns the folder; delete it with
    /// [closeFileDatabase] at the end.
    Future<Directory> useFileDatabase(WidgetTester tester) async {
      final folder = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('pos_widget_backup'),
      ))!;
      await tester.runAsync(() => db.close());
      db = DatabaseService(
        factory: databaseFactoryFfi,
        path: p.join(folder.path, 'pos.db'),
      );
      return folder;
    }

    Future<void> closeFileDatabase(WidgetTester tester, Directory folder) =>
        tester.runAsync(() async {
          await db.close();
          await folder.delete(recursive: true);
        });

    /// A one-item sale, saved on the real clock.
    Future<void> addLatteSale(WidgetTester tester, DateTime at) async {
      await tester.runAsync(
        () => db.insertSale(
          Sale(
            createdAt: at,
            subtotal: 15000,
            total: 15000,
            items: const [
              SaleItem(
                menuItemId: 'cof-latte',
                name: 'Latte',
                unitPrice: 15000,
                quantity: 1,
              ),
            ],
            payment: const Payment.cash(cashReceived: 15000, changeAmount: 0),
          ),
        ),
      );
    }

    testWidgets('Backup & restore: back up, then restore it with the owner '
        'PIN', (WidgetTester tester) async {
      final folder = await useFileDatabase(tester);
      await addLatteSale(tester, DateTime.now());
      await openSettings(tester);
      await openSection(tester, 'Backup & restore');
      expect(find.text('No backup yet'), findsOneWidget);

      // ----- Back up: the share sheet gets the file -----
      await tester.tap(find.text('Back up now'));
      await pumpUntilFound(tester, find.text('Backup saved.'));
      expect(sharedFiles, hasLength(1));
      expect(
        p.basename(sharedFiles.single),
        matches(RegExp(r'^pos-backup-\d{4}-\d\d-\d\d-\d{4}\.db$')),
      );
      expect(find.textContaining('Last backup:'), findsOneWidget);
      expect(find.textContaining('(today)'), findsOneWidget);

      // A second sale after the backup.
      await addLatteSale(tester, DateTime.now());

      // ----- Restore: the file's details, a confirmation, the PIN -----
      pickedPath = sharedFiles.single;
      await tester.tap(find.text('Choose backup file'));
      await pumpUntilFound(tester, find.text('Restore this backup?'));
      expect(find.textContaining('1 order'), findsOneWidget);
      await tester.tap(find.widgetWithText(AppButton, 'Restore'));
      await tester.pumpAndSettle();
      await pumpUntilFound(tester, find.text('Enter owner PIN'));
      await typePin(tester, '2468');
      await tester.tap(find.widgetWithText(AppButton, 'Restore').last);

      // Everyone signs in again, with the restored data.
      await pumpUntilFound(tester, find.text("Who's working?"));
      expect(find.textContaining('Backup restored.'), findsOneWidget);
      expect(staff.current, isNull);
      expect(
        (await tester.runAsync(() => db.getSale(2))),
        isNull, // the sale made after the backup is gone
      );
      expect((await tester.runAsync(() => db.getSale(1)))!.total, 15000);
      final log = (await tester.runAsync(
        () => db.getAuditLog(from: DateTime(2000), to: DateTime(2100)),
      ))!;
      expect(log.first.action, AuditAction.backupRestored);

      await closeFileDatabase(tester, folder);
    });

    testWidgets('Backup & restore: a file that is not a backup is refused', (
      WidgetTester tester,
    ) async {
      final folder = await useFileDatabase(tester);
      final notes = File(p.join(folder.path, 'notes.txt'));
      await tester.runAsync(() => notes.writeAsString('hello ' * 50));
      pickedPath = notes.path;

      await openSettings(tester);
      await openSection(tester, 'Backup & restore');
      await tester.tap(find.text('Choose backup file'));
      await pumpUntilFound(tester, find.text("Can't restore this file"));
      expect(
        find.textContaining("isn't a backup from this app"),
        findsOneWidget,
      );
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Restore this backup?'), findsNothing);

      await closeFileDatabase(tester, folder);
    });
  });
}
