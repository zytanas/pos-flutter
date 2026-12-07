import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/add_on.dart';
import 'package:pos_flutter/models/cart_item.dart';
import 'package:pos_flutter/models/menu.dart';
import 'package:pos_flutter/models/menu_item.dart';
import 'package:pos_flutter/screens/item_options_dialog.dart';
import 'package:pos_flutter/screens/order_complete_screen.dart';
import 'package:pos_flutter/screens/payment_dialog.dart';
import 'package:pos_flutter/services/backup_service.dart';
import 'package:pos_flutter/services/database_service.dart';
import 'package:pos_flutter/services/settings_service.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/widgets/app_button.dart';
import 'package:pos_flutter/widgets/backup_reminder_banner.dart';
import 'package:pos_flutter/widgets/cart_panel.dart';
import 'package:pos_flutter/widgets/category_tabs.dart';
import 'package:pos_flutter/widgets/confirm_dialog.dart';
import 'package:pos_flutter/widgets/menu_tile.dart';
import 'package:pos_flutter/widgets/search_field.dart';

/// The main cashier screen (Order screen.png): the menu with search and
/// category tabs on the left, the 400px cart panel on the right.
///
/// Dart/Flutter note: a StatefulWidget comes in two parts:
///   1. `OrderScreen`: the widget itself (its config, which never changes)
///   2. `_OrderScreenState`: the data that changes (selected category, cart)
/// When you change data inside `setState(() { ... })`, Flutter re-runs
/// `build()` and redraws, much like Vue re-renders when reactive data changes.
/// Unlike Vue, changing a variable *without* setState won't update the screen.
class OrderScreen extends StatefulWidget {
  /// Where the menu is loaded from and where sales are saved.
  final DatabaseService databaseService;

  /// The owner's settings, for the receipt on the Order complete screen.
  final SettingsService settingsService;

  /// For the reminder after a week without a backup.
  final BackupService backupService;

  const OrderScreen({
    super.key,
    required this.databaseService,
    required this.settingsService,
    required this.backupService,
  });

  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> {
  /// The selected tab's category id, or null for "All".
  String? _selectedCategoryId;
  final List<CartItem> _cartItems = [];

  /// What's typed in the search field. Empty shows everything.
  String _searchQuery = '';

  /// When the first item of the current order was added (shown in the cart
  /// header). Null while the cart is empty.
  DateTime? _orderStartedAt;

  /// The menu, loaded from the database. Empty until loading finishes.
  Menu _menu = Menu.empty;
  bool _isLoadingMenu = true;
  bool _menuLoadFailed = false;

  /// True after the backup reminder's × was tapped (until the app is
  /// opened again).
  bool _backupReminderHidden = false;

  /// Dart/Flutter note: `initState()` runs once, when the screen first
  /// appears, like Vue's `mounted()`. It can't be `async` itself, so it
  /// starts the async loading and lets it finish in the background.
  @override
  void initState() {
    super.initState();
    _loadMenu();
    // When the owner changes the menu (Menu management), load it again so
    // the grid shows the new prices, order and sold-out items.
    //
    // Flutter note: a ValueNotifier is a value you can "watch", like a Vue
    // ref with a watcher. addListener registers the function to call.
    widget.databaseService.menuRevision.addListener(_onMenuChanged);
  }

  @override
  void dispose() {
    // Stop watching when this screen goes away (like removing an event
    // listener in Vue's beforeUnmount).
    widget.databaseService.menuRevision.removeListener(_onMenuChanged);
    super.dispose();
  }

  /// Reloads quietly: no spinner, so the grid doesn't flash.
  void _onMenuChanged() => _loadMenu(showSpinner: false);

  Future<void> _loadMenu({bool showSpinner = true}) async {
    if (showSpinner) {
      setState(() {
        _isLoadingMenu = true;
        _menuLoadFailed = false;
      });
    }
    try {
      // Dart note: inside the State class, `widget` is the OrderScreen
      // itself, so `widget.databaseService` reads its field (like reading a
      // prop in Vue).
      final menu = await widget.databaseService.getMenu();
      if (!mounted) return;
      setState(() {
        _menu = menu;
        _isLoadingMenu = false;
        _menuLoadFailed = false;
        // If the selected tab's category is gone, go back to "All".
        if (_selectedCategoryId != null &&
            !menu.categories.any((c) => c.id == _selectedCategoryId)) {
          _selectedCategoryId = null;
        }
      });
    } catch (error, stackTrace) {
      // Dart note: `catch (error, stackTrace)` works like JS try/catch, and
      // can also give you the stack trace. debugPrint writes to the console.
      debugPrint('Could not load menu: $error\n$stackTrace');
      if (!mounted) return;
      setState(() {
        _isLoadingMenu = false;
        _menuLoadFailed = true;
      });
    }
  }

  // ---------- Computed values (getters) ----------

  /// How many items each category has, by category id, e.g.
  /// {'coffee': 6}. Counts the whole menu, so they don't change while
  /// searching.
  Map<String, int> get _categoryCounts {
    final counts = <String, int>{};
    for (final item in _menu.items) {
      counts[item.categoryId] = (counts[item.categoryId] ?? 0) + 1;
    }
    return counts;
  }

  /// Menu items for the selected tab whose name matches the search.
  ///
  /// Dart note: `.where()` is like JS `.filter()`, but it returns a lazy
  /// "Iterable", so we call `.toList()` to get a real List.
  List<MenuItem> get _visibleItems {
    final query = _searchQuery.trim().toLowerCase();
    return _menu.items.where((item) {
      final inCategory =
          _selectedCategoryId == null || item.categoryId == _selectedCategoryId;
      final matchesSearch =
          query.isEmpty || item.name.toLowerCase().contains(query);
      return inCategory && matchesSearch;
    }).toList();
  }

  /// Dart note: `.fold()` is like JS `.reduce()` with a starting value.
  int get _subtotal =>
      _cartItems.fold(0, (sum, cartItem) => sum + cartItem.lineTotal);

  /// Same as subtotal here: the Senior/PWD discount is chosen in the
  /// payment dialog, after Charge is pressed.
  int get _total => _subtotal;

  /// How many of [item] are in the cart, all sizes together (the ×N badge).
  int _quantityInCart(MenuItem item) {
    var quantity = 0;
    for (final cartItem in _cartItems) {
      if (cartItem.menuItem.id == item.id) {
        quantity += cartItem.quantity;
      }
    }
    return quantity;
  }

  // ---------- Cart actions ----------

  /// A tile was tapped. Items with sizes or add-ons open the picker first;
  /// the rest (a pastry) go straight into the cart. Sold-out tiles can't be
  /// tapped at all (see MenuTile), but we check again to be safe.
  Future<void> _onItemTapped(MenuItem item) async {
    if (!item.isAvailable) return;
    if (!item.hasOptions) {
      _addToCart(item, item.defaultSize, const []);
      return;
    }

    final choice = await showItemOptionsDialog(
      context: context,
      item: item,
      addOns: _menu.addOnsFor(item),
    );
    if (choice == null || !mounted) return;
    _addToCart(item, choice.size, choice.addOns);
  }

  /// Adds one of [item] with this size and add-ons. The exact same choice
  /// adds to the existing line; anything different gets its own line.
  void _addToCart(MenuItem item, MenuSize size, List<AddOn> addOns) {
    setState(() {
      if (_cartItems.isEmpty) {
        _orderStartedAt = DateTime.now();
      }
      final index = _cartItems.indexWhere(
        (cartItem) => cartItem.hasSameChoice(item, size, addOns),
      );
      if (index == -1) {
        _cartItems.add(CartItem(menuItem: item, size: size, addOns: addOns));
      } else {
        _cartItems[index].quantity++;
      }
    });
  }

  /// The pencil on a cart line: pick a different size or add-ons for it.
  /// The quantity stays. If the new choice matches another line, the two
  /// lines become one (2 + 1 = 3).
  Future<void> _editCartItem(CartItem cartItem) async {
    final item = cartItem.menuItem;
    final choice = await showItemOptionsDialog(
      context: context,
      item: item,
      addOns: _menu.addOnsFor(item),
      initial: (size: cartItem.size, addOns: cartItem.addOns),
    );
    if (choice == null || !mounted) return;

    setState(() {
      final index = _cartItems.indexOf(cartItem);
      if (index == -1) return; // removed while the picker was open
      final match = _cartItems.indexWhere(
        (other) =>
            other != cartItem &&
            other.hasSameChoice(item, choice.size, choice.addOns),
      );
      if (match == -1) {
        _cartItems[index] = CartItem(
          menuItem: item,
          size: choice.size,
          addOns: choice.addOns,
          quantity: cartItem.quantity,
        );
      } else {
        _cartItems[match].quantity += cartItem.quantity;
        _cartItems.removeAt(index);
      }
    });
  }

  void _increaseQuantity(CartItem cartItem) {
    setState(() {
      cartItem.quantity++;
    });
  }

  /// Going below 1 removes the item from the cart.
  void _decreaseQuantity(CartItem cartItem) {
    setState(() {
      if (cartItem.quantity > 1) {
        cartItem.quantity--;
      } else {
        _removeAndResetIfEmpty(cartItem);
      }
    });
  }

  void _removeFromCart(CartItem cartItem) {
    setState(() {
      _removeAndResetIfEmpty(cartItem);
    });
  }

  /// Removes one line; if that empties the cart, the next item added starts
  /// a new order (with a new start time). Call inside setState.
  void _removeAndResetIfEmpty(CartItem cartItem) {
    _cartItems.remove(cartItem);
    if (_cartItems.isEmpty) {
      _orderStartedAt = null;
    }
  }

  /// Empties the cart. Call inside setState.
  void _resetOrder() {
    _cartItems.clear();
    _orderStartedAt = null;
  }

  /// Asks before clearing, because losing a whole order by accident during
  /// a rush is costly.
  ///
  /// Dart note: `async` / `await` / `Future` work like JS async/await and
  /// Promise. The dialog's Future completes when it closes.
  Future<void> _confirmClearCart() async {
    final confirmed = await showConfirmDialog(
      context: context,
      title: 'Clear this order?',
      message: 'All items will be removed from the cart.',
      confirmLabel: 'Clear order',
    );

    // Dart note: `mounted` checks that this screen still exists after the
    // wait.
    if (confirmed && mounted) {
      // Dart note: passing `_resetOrder` (no parentheses) hands over the
      // function itself, the same as `setState(() => _resetOrder())`.
      setState(_resetOrder);
    }
  }

  /// Opens the payment dialog. If the cashier confirms, the dialog saves the
  /// sale; we then clear the cart and show the order-complete screen.
  /// If they cancel, nothing is saved and the cart stays as it was.
  ///
  /// [withDiscount] opens the dialog with the Senior/PWD discount already
  /// switched on.
  Future<void> _charge({bool withDiscount = false}) async {
    if (_cartItems.isEmpty) return;

    final savedSale = await showPaymentDialog(
      context: context,
      cartItems: _cartItems,
      databaseService: widget.databaseService,
      vatRegistered: widget.settingsService.current.vatRegistered,
      startWithDiscount: withDiscount,
    );
    if (savedSale == null || !mounted) return;

    setState(_resetOrder);

    // Flutter note: Navigator works like a stack of screens (similar to
    // Vue Router's history). `push` puts a new screen on top; that screen's
    // "New order" button calls `pop` to come back here.
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => OrderCompleteScreen(
          sale: savedSale,
          settings: widget.settingsService.current,
        ),
      ),
    );
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // When the Android keyboard opens (search field), let it cover the
      // bottom of the screen instead of squeezing the whole layout.
      resizeToAvoidBottomInset: false,
      // The menu area is white so the grey tiles stand out (Order screen.png).
      backgroundColor: AppColors.surface,
      // SafeArea keeps content away from the status bar and camera cutout.
      body: SafeArea(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _buildMenuSide()),
            CartPanel(
              cartItems: _cartItems,
              subtotal: _subtotal,
              total: _total,
              orderStartedAt: _orderStartedAt,
              onIncrease: _increaseQuantity,
              onDecrease: _decreaseQuantity,
              onRemove: _removeFromCart,
              onEdit: _editCartItem,
              onClear: _confirmClearCart,
              onCharge: _charge,
              onChargeWithDiscount: () => _charge(withDiscount: true),
            ),
          ],
        ),
      ),
    );
  }

  /// The backup reminder, when one is due; otherwise nothing.
  Widget _buildBackupReminder() {
    final backups = widget.backupService;
    // Rebuilds when a backup is made, so the reminder goes away.
    return ValueListenableBuilder<DateTime?>(
      valueListenable: backups.lastBackupAt,
      builder: (context, lastBackup, child) {
        final now = widget.databaseService.now();
        if (_backupReminderHidden || !backups.reminderDue(now)) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.only(top: AppSpacing.s16),
          child: BackupReminderBanner(
            daysSinceBackup: backups.daysSinceLastBackup(now),
            onDismiss: () => setState(() => _backupReminderHidden = true),
          ),
        );
      },
    );
  }

  Widget _buildMenuSide() {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.s24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(child: Text('Menu', style: AppTextStyles.title)),
              SizedBox(
                width: AppSizes.searchFieldWidth,
                child: SearchField(
                  onChanged: (text) => setState(() => _searchQuery = text),
                ),
              ),
            ],
          ),
          _buildBackupReminder(),
          const SizedBox(height: AppSpacing.s16),
          if (_isLoadingMenu)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else if (_menuLoadFailed)
            Expanded(child: _buildMenuError())
          else ...[
            CategoryTabs(
              categories: _menu.categories,
              counts: _categoryCounts,
              totalCount: _menu.items.length,
              selectedCategoryId: _selectedCategoryId,
              onSelected: (categoryId) {
                setState(() {
                  _selectedCategoryId = categoryId;
                });
              },
            ),
            const SizedBox(height: AppSpacing.s16),
            Expanded(child: _buildMenuGrid()),
          ],
        ],
      ),
    );
  }

  Widget _buildMenuGrid() {
    final items = _visibleItems;
    if (items.isEmpty) {
      return Center(
        child: Text(
          _searchQuery.trim().isEmpty
              ? 'No items in this category.'
              : 'No items match "${_searchQuery.trim()}".',
          style: AppTextStyles.body.copyWith(color: AppColors.muted),
        ),
      );
    }

    // GridView.builder only builds the tiles that are on screen, which keeps
    // it fast even with a big menu.
    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: AppSizes.menuGridColumns,
        mainAxisExtent: AppSizes.menuTileHeight,
        crossAxisSpacing: AppSpacing.s12,
        mainAxisSpacing: AppSpacing.s12,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return MenuTile(
          item: item,
          categoryName: _menu.categoryName(item.categoryId),
          quantityInCart: _quantityInCart(item),
          onTap: () => _onItemTapped(item),
        );
      },
    );
  }

  /// Shown if the menu couldn't be read from the database.
  Widget _buildMenuError() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.error_outline,
            size: AppSizes.iconXLarge,
            color: AppColors.danger,
          ),
          const SizedBox(height: AppSpacing.s16),
          const Text('Could not load the menu.', style: AppTextStyles.body),
          const SizedBox(height: AppSpacing.s16),
          AppButton(
            label: 'Try again',
            icon: Icons.refresh,
            onPressed: _loadMenu,
          ),
        ],
      ),
    );
  }
}
