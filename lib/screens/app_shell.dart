import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/staff_member.dart';
import 'package:pos_flutter/screens/lock_screen.dart';
import 'package:pos_flutter/screens/menu_management_screen.dart';
import 'package:pos_flutter/screens/order_screen.dart';
import 'package:pos_flutter/screens/owner_pin_screen.dart';
import 'package:pos_flutter/screens/placeholder_screen.dart';
import 'package:pos_flutter/screens/sales_history_screen.dart';
import 'package:pos_flutter/screens/settings_screen.dart';
import 'package:pos_flutter/services/backup_service.dart';
import 'package:pos_flutter/services/database_service.dart';
import 'package:pos_flutter/services/settings_service.dart';
import 'package:pos_flutter/services/staff_service.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/widgets/nav_rail.dart';
import 'package:pos_flutter/widgets/owner_mode_badge.dart';

/// The app's frame: the navigation rail on the left, the selected section
/// on the right, and the lock screen over everything while nobody is
/// signed in.
///
/// All sections stay alive while you switch between them (IndexedStack),
/// so the cart on the Order screen isn't lost when you peek at History.
/// The whole frame also stays alive under the lock screen, so a cashier
/// who locks mid-order finds the cart still there.
///
/// OWNER MODE: Menu, Reports and Settings are for the owner.
/// - When the owner is signed in, they open straight away.
/// - When a cashier is signed in, they show the PIN screen until the
///   owner PIN is entered. That owner mode ends as soon as you go to
///   Order or History, on Lock, or when the app goes to the background.
///
/// Locking: Lock signs out (the lock screen shows). Going to the
/// background signs out too while the owner is signed in, so an
/// unattended tablet is never left with the owner's access.
class AppShell extends StatefulWidget {
  final DatabaseService databaseService;

  /// The owner's settings (store info, receipt options), shared by the
  /// screens that print receipts and the Settings tab that edits them.
  final SettingsService settingsService;

  /// Who is signed in, and every PIN. One for the whole app, so the count
  /// of wrong PINs is shared by all the PIN screens.
  final StaffService staffService;

  /// Backups, and the reminder on the Order screen.
  final BackupService backupService;

  const AppShell({
    super.key,
    required this.databaseService,
    required this.settingsService,
    required this.staffService,
    required this.backupService,
  });

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  AppDestination _selected = AppDestination.order;

  /// True after a cashier's session got the owner PIN, until they leave
  /// the owner-only sections.
  bool _ownerUnlocked = false;

  /// Flutter note: AppLifecycleListener calls these functions when the app
  /// changes state, like the browser's `visibilitychange` event.
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onHide: _onHide,
  );

  StaffService get _staff => widget.staffService;

  bool get _ownerMode => _staff.current?.isOwner == true || _ownerUnlocked;

  @override
  void initState() {
    super.initState();
    // Reading a `late` field creates it; this starts listening right away.
    _lifecycle;
    _signedInId = _staff.current?.id;
    _staff.signedIn.addListener(_onSignedInChanged);
  }

  @override
  void dispose() {
    // Stop listening when the shell goes away, or Flutter would keep
    // calling a widget that no longer exists.
    _lifecycle.dispose();
    _staff.signedIn.removeListener(_onSignedInChanged);
    super.dispose();
  }

  /// The id of who was signed in last time [_onSignedInChanged] ran.
  String? _signedInId;

  /// Someone signed in or out: owner mode from a cashier's owner PIN never
  /// carries over to the next person. (A rename also changes `signedIn`,
  /// but keeps the id, so it changes nothing here.)
  void _onSignedInChanged() {
    final id = _staff.current?.id;
    if (!mounted || id == _signedInId) return;
    _signedInId = id;
    setState(() {
      _ownerUnlocked = false;
      if (_staff.current == null) {
        // The next person starts on the Order screen.
        _selected = AppDestination.order;
      }
    });
  }

  void _onHide() {
    if (_staff.current?.isOwner == true) {
      _lock();
    } else if (_ownerUnlocked && mounted) {
      setState(() => _ownerUnlocked = false);
    }
  }

  Future<void> _lock() async {
    if (!mounted) return;
    // Close any dialog or pushed screen first, so nothing is left on top
    // of the lock screen.
    Navigator.of(context).popUntil((route) => route.isFirst);
    await _staff.lock();
  }

  /// Goes up by one after a backup is restored. The sections are built
  /// under a key made from it, so they all start over and load the
  /// restored data (nothing from before is left on screen).
  int _dataGeneration = 0;

  /// After Settings → Backup & restore replaced all data.
  Future<void> _onRestored(String safetyName) async {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).popUntil((route) => route.isFirst);
    await widget.settingsService.load();
    if (!mounted) return;
    // The restored staff list may be different: everyone signs in again.
    _staff.forgetSignIn();
    setState(() {
      _dataGeneration++;
      _selected = AppDestination.order;
      _ownerUnlocked = false;
    });
    messenger
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Backup restored. The data from before was saved on this tablet '
            'as $safetyName. Sign in to continue.',
          ),
        ),
      );
  }

  void _select(AppDestination destination) {
    setState(() {
      _selected = destination;
      if (!destination.isOwnerOnly) _ownerUnlocked = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    // Flutter note: ValueListenableBuilder rebuilds its part of the screen
    // whenever the ValueNotifier changes (like a computed in Vue).
    return ValueListenableBuilder<StaffMember?>(
      valueListenable: _staff.signedIn,
      builder: (context, signedIn, _) {
        final locked = signedIn == null;
        return Stack(
          children: [
            // Offstage hides the frame without throwing it away, and
            // TickerMode pauses its animations while it's hidden.
            Offstage(
              offstage: locked,
              child: TickerMode(enabled: !locked, child: _buildFrame(signedIn)),
            ),
            if (locked) LockScreen(staffService: _staff),
          ],
        );
      },
    );
  }

  Widget _buildFrame(StaffMember? signedIn) {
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
            onSelected: _select,
            signedIn: signedIn,
            onLock: _lock,
          ),
          Expanded(
            // Flutter note: IndexedStack builds every child but shows only
            // the one at `index` (like `v-show` in Vue, not `v-if`), so
            // hidden sections keep their state.
            //
            // Dart note: `_selected.index` is the enum value's position
            // (order = 0, history = 1...). The pages are built by looping
            // over the same enum, so their positions always match.
            child: KeyedSubtree(
              key: ValueKey(_dataGeneration),
              child: IndexedStack(
                index: _selected.index,
                children: [
                  for (final destination in AppDestination.values)
                    _pageFor(destination),
                ],
              ),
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
        backupService: widget.backupService,
      ),
      AppDestination.history => SalesHistoryScreen(
        databaseService: widget.databaseService,
        staffService: _staff,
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
        page: SettingsScreen(
          settingsService: widget.settingsService,
          staffService: _staff,
          backupService: widget.backupService,
          databaseService: widget.databaseService,
          onRestored: _onRestored,
        ),
      ),
    };
  }

  /// [page] in owner mode, otherwise the PIN screen in its place.
  Widget _ownerOnly({required String title, required Widget page}) {
    if (_ownerMode) return page;
    return OwnerPinScreen(
      // A key per section, so each PIN screen keeps its own typed digits.
      key: ValueKey('pin-$title'),
      staffService: _staff,
      title: title,
      onUnlocked: () => setState(() => _ownerUnlocked = true),
    );
  }
}
