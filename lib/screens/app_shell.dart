import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/screens/order_screen.dart';
import 'package:pos_flutter/screens/placeholder_screen.dart';
import 'package:pos_flutter/services/database_service.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/widgets/nav_rail.dart';

/// The app's frame: the navigation rail on the left, the selected section
/// on the right.
///
/// All sections stay alive while you switch between them (IndexedStack),
/// so the cart on the Order screen isn't lost when you peek at History.
/// Full-screen steps like "Order complete" are pushed on top of the shell
/// with the Navigator, so they cover the rail, as in the designs.
class AppShell extends StatefulWidget {
  final DatabaseService databaseService;

  const AppShell({super.key, required this.databaseService});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  AppDestination _selected = AppDestination.order;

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
            // Lock does nothing yet; PINs and roles come in phase 9.
            onLock: null,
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
      ),
      AppDestination.history => PlaceholderScreen(
        title: 'Sales history',
        icon: destination.icon,
        phase: 8,
      ),
      AppDestination.menu => PlaceholderScreen(
        title: 'Menu management',
        icon: destination.icon,
        phase: 6,
      ),
      AppDestination.reports => PlaceholderScreen(
        title: 'Reports',
        icon: destination.icon,
        phase: 11,
      ),
      AppDestination.settings => PlaceholderScreen(
        title: 'Settings',
        icon: destination.icon,
        phase: 9,
      ),
    };
  }
}
