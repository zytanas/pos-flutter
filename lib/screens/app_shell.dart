import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/screens/menu_management_screen.dart';
import 'package:pos_flutter/screens/order_screen.dart';
import 'package:pos_flutter/screens/owner_pin_screen.dart';
import 'package:pos_flutter/screens/placeholder_screen.dart';
import 'package:pos_flutter/screens/sales_history_screen.dart';
import 'package:pos_flutter/screens/settings_screen.dart';
import 'package:pos_flutter/services/database_service.dart';
import 'package:pos_flutter/services/owner_pin_service.dart';
import 'package:pos_flutter/services/settings_service.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/widgets/nav_rail.dart';
import 'package:pos_flutter/widgets/owner_mode_badge.dart';

/// The app's frame: the navigation rail on the left, the selected section
/// on the right.
///
/// All sections stay alive while you switch between them (IndexedStack),
/// so the cart on the Order screen isn't lost when you peek at History.
/// Full-screen steps like "Order complete" are pushed on top of the shell
/// with the Navigator, so they cover the rail, as in the designs.
///
/// OWNER MODE: Menu, Reports and Settings are for the owner. They show the
/// PIN screen until the owner PIN is entered; then all three are open
/// ("owner mode") until Lock is tapped or the app goes to the background.
class AppShell extends StatefulWidget {
  final DatabaseService databaseService;

  /// The owner's settings (store info, receipt options), shared by the
  /// screens that print receipts and the Settings tab that edits them.
  final SettingsService settingsService;

  const AppShell({
    super.key,
    required this.databaseService,
    required this.settingsService,
  });

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  AppDestination _selected = AppDestination.order;

  /// True after the owner PIN was entered, until Lock.
  bool _ownerMode = false;

  /// One service for the whole app, so the count of wrong PINs is shared
  /// by all the PIN screens (trying Menu, then Reports doesn't reset it).
  late final OwnerPinService _pinService = OwnerPinService(
    widget.databaseService,
  );

  /// Locks owner mode when the app is hidden (home button, switching apps,
  /// screen off), so an unattended tablet doesn't stay unlocked.
  ///
  /// Flutter note: AppLifecycleListener calls these functions when the app
  /// changes state, like the browser's `visibilitychange` event.
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onHide: _lock,
  );

  @override
  void initState() {
    super.initState();
    // Reading a `late` field creates it; this starts listening right away.
    _lifecycle;
  }

  @override
  void dispose() {
    // Stop listening when the shell goes away, or Flutter would keep
    // calling a widget that no longer exists.
    _lifecycle.dispose();
    super.dispose();
  }

  void _lock() {
    if (_ownerMode && mounted) {
      setState(() => _ownerMode = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // When the Android keyboard opens (search field), let it cover the
      // bottom of the screen instead of squeezing the whole layout.
      resizeToAvoidBottomInset: false,
      backgroundColor: AppColors.background,
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppNavRail(
            selected: _selected,
            onSelected: (destination) =>
                setState(() => _selected = destination),
            // Lock only does something while owner mode is on. Cashier
            // PINs and locking the whole app come in phase 9.
            onLock: _ownerMode ? _lock : null,
          ),
          Expanded(
            // Flutter note: IndexedStack builds every child but shows only
            // the one at `index` (like `v-show` in Vue, not `v-if`), so
            // hidden sections keep their state.
            //
            // Dart note: `_selected.index` is the enum value's position
            // (order = 0, history = 1...). The pages are built by looping
            // over the same enum, so their positions always match.
            child: IndexedStack(
              index: _selected.index,
              children: [
                for (final destination in AppDestination.values)
                  _pageFor(destination),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _pageFor(AppDestination destination) {
    return switch (destination) {
      AppDestination.order => OrderScreen(
        databaseService: widget.databaseService,
        settingsService: widget.settingsService,
      ),
      AppDestination.history => SalesHistoryScreen(
        databaseService: widget.databaseService,
        pinService: _pinService,
        settingsService: widget.settingsService,
      ),
      AppDestination.menu => _ownerOnly(
        title: 'Menu management',
        page: MenuManagementScreen(databaseService: widget.databaseService),
      ),
      AppDestination.reports => _ownerOnly(
        title: 'Reports',
        page: PlaceholderScreen(
          title: 'Reports',
          icon: destination.icon,
          phase: 11,
          trailing: const OwnerModeBadge(),
        ),
      ),
      AppDestination.settings => _ownerOnly(
        title: 'Settings',
        page: SettingsScreen(settingsService: widget.settingsService),
      ),
    };
  }

  /// [page] in owner mode, otherwise the PIN screen in its place.
  Widget _ownerOnly({required String title, required Widget page}) {
    if (_ownerMode) return page;
    return OwnerPinScreen(
      // A key per section, so each PIN screen keeps its own typed digits.
      key: ValueKey('pin-$title'),
      pinService: _pinService,
      title: title,
      onUnlocked: () => setState(() => _ownerMode = true),
    );
  }
}
