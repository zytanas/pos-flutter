import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/cart_item.dart';
import 'package:pos_flutter/models/menu_item.dart';
import 'package:pos_flutter/models/sale.dart';
import 'package:pos_flutter/services/database_service.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/utils/currency.dart';
import 'package:pos_flutter/widgets/cart_panel.dart';
import 'package:pos_flutter/widgets/category_tabs.dart';
import 'package:pos_flutter/widgets/menu_tile.dart';

/// The main cashier screen: menu on the left (about 65%), cart on the
/// right (about 35%).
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

  const OrderScreen({super.key, required this.databaseService});

  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> {
  static const String _allCategory = 'All';

  String _selectedCategory = _allCategory;
  final List<CartItem> _cartItems = [];

  /// The menu, loaded from the database. Empty until loading finishes.
  List<MenuItem> _menuItems = [];
  bool _isLoadingMenu = true;
  bool _menuLoadFailed = false;

  /// True while a sale is being saved. Disables the Charge button.
  bool _isSaving = false;

  /// Dart/Flutter note: `initState()` runs once, when the screen first
  /// appears, like Vue's `mounted()`. It can't be `async` itself, so it
  /// starts the async loading and lets it finish in the background.
  @override
  void initState() {
    super.initState();
    _loadMenu();
  }

  Future<void> _loadMenu() async {
    setState(() {
      _isLoadingMenu = true;
      _menuLoadFailed = false;
    });
    try {
      // Dart note: inside the State class, `widget` is the OrderScreen
      // itself, so `widget.databaseService` reads its field (like reading a
      // prop in Vue).
      final items = await widget.databaseService.getMenuItems();
      if (!mounted) return;
      setState(() {
        _menuItems = items;
        _isLoadingMenu = false;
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

  /// Category tabs, in the order each category first appears in the menu.
  ///
  /// Dart note: `{...}` with single values creates a *Set* (a list without
  /// duplicates that keeps insertion order), like a JS `new Set(...)`.
  List<String> get _categories => [
    _allCategory,
    ...{for (final item in _menuItems) item.category},
  ];

  /// Menu items for the selected tab.
  ///
  /// Dart note: `.where()` is like JS `.filter()`, but it returns a lazy
  /// "Iterable", so we call `.toList()` to get a real List.
  List<MenuItem> get _visibleItems {
    if (_selectedCategory == _allCategory) {
      return _menuItems;
    }
    return _menuItems
        .where((item) => item.category == _selectedCategory)
        .toList();
  }

  /// Dart note: `.fold()` is like JS `.reduce()` with a starting value.
  int get _subtotal =>
      _cartItems.fold(0, (sum, cartItem) => sum + cartItem.lineTotal);

  /// Same as subtotal for now. Senior/PWD discounts come in phase 3.
  int get _total => _subtotal;

  int _quantityInCart(MenuItem item) {
    for (final cartItem in _cartItems) {
      if (cartItem.menuItem.id == item.id) {
        return cartItem.quantity;
      }
    }
    return 0;
  }

  // ---------- Cart actions ----------

  void _addToCart(MenuItem item) {
    setState(() {
      final index = _cartItems.indexWhere(
        (cartItem) => cartItem.menuItem.id == item.id,
      );
      if (index == -1) {
        _cartItems.add(CartItem(menuItem: item));
      } else {
        _cartItems[index].quantity++;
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
        _cartItems.remove(cartItem);
      }
    });
  }

  void _removeFromCart(CartItem cartItem) {
    setState(() {
      _cartItems.remove(cartItem);
    });
  }

  /// Asks before clearing, because losing a whole order by accident during
  /// a rush is costly.
  ///
  /// Dart note: `async` / `await` / `Future` work like JS async/await and
  /// Promise. `showDialog` returns a Future that completes when the dialog
  /// closes, with the value passed to `Navigator.pop()`.
  Future<void> _confirmClearCart() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Clear this order?'),
        content: const Text(
          'All items will be removed from the cart.',
          style: TextStyle(fontSize: 18),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel', style: TextStyle(fontSize: 18)),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('Clear order', style: TextStyle(fontSize: 18)),
          ),
        ],
      ),
    );

    // Dart note: `confirmed` is a `bool?` (a bool *or null*) because the
    // dialog returns null if the cashier taps outside it. `== true` handles
    // all three cases. `mounted` checks that this screen still exists after
    // the wait.
    if (confirmed == true && mounted) {
      setState(() {
        _cartItems.clear();
      });
    }
  }

  /// Saves the current order as a Sale, then clears the cart for the next
  /// customer. (Phase 3 will put a payment dialog in front of this.)
  Future<void> _charge() async {
    if (_isSaving || _cartItems.isEmpty) return;

    setState(() {
      _isSaving = true;
    });

    final sale = Sale.fromCart(_cartItems, total: _total);
    // Grab the messenger now: after an `await`, `context` might no longer
    // be safe to use.
    final messenger = ScaffoldMessenger.of(context);

    try {
      final saleId = await widget.databaseService.insertSale(sale);
      if (!mounted) return;
      setState(() {
        _cartItems.clear();
      });
      messenger.showSnackBar(
        SnackBar(
          content: Text('Order #$saleId saved · ${formatPeso(sale.total)}'),
        ),
      );
    } catch (error, stackTrace) {
      // The cart is kept, so the cashier can simply try again.
      debugPrint('Could not save sale: $error\n$stackTrace');
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Could not save the order. Please try again.'),
          backgroundColor: AppColors.danger,
        ),
      );
    } finally {
      // Dart note: `finally` runs whether the try succeeded or failed,
      // same as in JS.
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // SafeArea keeps content away from the status bar and camera cutout.
      body: SafeArea(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: AppSpacing.menuFlex, child: _buildMenuSide()),
            Expanded(
              flex: AppSpacing.cartFlex,
              child: CartPanel(
                cartItems: _cartItems,
                subtotal: _subtotal,
                total: _total,
                onIncrease: _increaseQuantity,
                onDecrease: _decreaseQuantity,
                onRemove: _removeFromCart,
                onClear: _confirmClearCart,
                onCharge: _isSaving ? null : _charge,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuSide() {
    if (_isLoadingMenu) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_menuLoadFailed) {
      return _buildMenuError();
    }

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        children: [
          CategoryTabs(
            categories: _categories,
            selectedCategory: _selectedCategory,
            onSelected: (category) {
              setState(() {
                _selectedCategory = category;
              });
            },
          ),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            // GridView.builder only builds the tiles that are on screen,
            // which keeps it fast even with a big menu.
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: AppSpacing.menuTileMaxWidth,
                childAspectRatio: 1.15,
                crossAxisSpacing: AppSpacing.md,
                mainAxisSpacing: AppSpacing.md,
              ),
              itemCount: _visibleItems.length,
              itemBuilder: (context, index) {
                final item = _visibleItems[index];
                return MenuTile(
                  item: item,
                  quantityInCart: _quantityInCart(item),
                  onTap: () => _addToCart(item),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// Shown if the menu couldn't be read from the database.
  Widget _buildMenuError() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 56, color: AppColors.danger),
          const SizedBox(height: AppSpacing.md),
          const Text('Could not load the menu.', style: AppTextStyles.body),
          const SizedBox(height: AppSpacing.md),
          FilledButton.icon(
            onPressed: _loadMenu,
            icon: const Icon(Icons.refresh),
            label: const Text('Try again', style: TextStyle(fontSize: 18)),
          ),
        ],
      ),
    );
  }
}
