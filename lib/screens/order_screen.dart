import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/cart_item.dart';
import 'package:pos_flutter/models/menu_item.dart';
import 'package:pos_flutter/services/sample_menu.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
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
  const OrderScreen({super.key});

  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> {
  static const String _allCategory = 'All';

  String _selectedCategory = _allCategory;
  final List<CartItem> _cartItems = [];

  // ---------- Computed values (getters) ----------

  /// Menu items for the selected tab.
  ///
  /// Dart note: `.where()` is like JS `.filter()`, but it returns a lazy
  /// "Iterable", so we call `.toList()` to get a real List.
  List<MenuItem> get _visibleItems {
    if (_selectedCategory == _allCategory) {
      return sampleMenu;
    }
    return sampleMenu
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

  void _charge() {
    // Placeholder until the payment screen is built in phase 3.
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Charge ${formatPeso(_total)}: payment screen coming in phase 3.',
        ),
      ),
    );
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
                onCharge: _charge,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuSide() {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        children: [
          CategoryTabs(
            // Dart note: `...` is the spread operator, same as in JS.
            categories: const [_allCategory, ...sampleCategories],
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
}
