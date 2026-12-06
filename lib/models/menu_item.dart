import 'package:pos_flutter/utils/currency.dart';

/// One item on the menu, e.g. "Café Latte" in Coffee, Regular ₱140.00 or
/// Large ₱160.00.
///
/// MONEY RULE: prices are stored as whole centavos in an `int`
/// (₱140.00 is stored as 14000). Decimal numbers (`double`) can't represent
/// money exactly (0.1 + 0.2 != 0.3, same as in JavaScript), and a POS must
/// never be off by a centavo. Use `formatPeso()` to display a price.
class MenuItem {
  // Dart note: `final` fields can be set once (in the constructor) and never
  // changed after, like a JS `const` binding.
  final String id;
  final String name;

  /// The `MenuCategory.id` this item belongs to.
  final String categoryId;

  /// The sizes it's sold in, cheapest/default first. Always at least one.
  /// An item sold in one size only (a pastry) has a single size with an
  /// empty name.
  final List<MenuSize> sizes;

  /// Which add-ons (`AddOn.id`) customers can pick for this item.
  final List<String> addOnIds;

  /// false = "Sold out" for now: still on the menu, but can't be ordered.
  final bool isAvailable;

  // Dart note: the curly braces make these *named* parameters, so you call it
  // like `MenuItem(id: 'x', name: 'y', ...)`, similar to passing an options
  // object in JS. `required` means you can't leave one out; the others have
  // a default value after `=`.
  const MenuItem({
    required this.id,
    required this.name,
    required this.categoryId,
    required this.sizes,
    this.addOnIds = const [],
    this.isAvailable = true,
  });

  /// A copy with some fields replaced, e.g.
  /// `item.copyWith(isAvailable: false)` for "sold out". See Menu.copyWith.
  MenuItem copyWith({
    String? id,
    String? name,
    String? categoryId,
    List<MenuSize>? sizes,
    List<String>? addOnIds,
    bool? isAvailable,
  }) {
    return MenuItem(
      id: id ?? this.id,
      name: name ?? this.name,
      categoryId: categoryId ?? this.categoryId,
      sizes: sizes ?? this.sizes,
      addOnIds: addOnIds ?? this.addOnIds,
      isAvailable: isAvailable ?? this.isAvailable,
    );
  }

  /// The size added when the cashier doesn't pick one, and whose price is
  /// shown on the menu tile.
  MenuSize get defaultSize => sizes.first;

  /// Every size with its price, for Menu management: "Regular ₱120.00 ·
  /// Large ₱140.00", or just "₱65.00" for a one-size item.
  String get priceSummary {
    return sizes
        .map(
          (size) => size.name.isEmpty
              ? formatPeso(size.price)
              : '${size.name} ${formatPeso(size.price)}',
        )
        .join(' · ');
  }

  /// Whether the cashier has something to choose (a size or add-ons) when
  /// adding this item. If not, tapping it adds it straight away.
  bool get hasOptions => sizes.length > 1 || addOnIds.isNotEmpty;

  /// "Regular · Large" for the menu tile, or null if the item has only one
  /// unnamed size.
  ///
  /// Dart note: `String?` means it may return null. `.where()` is like JS
  /// `.filter()`, `.map()` is the same as in JS, and `.join()` too.
  String? get sizeSummary {
    final names = sizes.map((size) => size.name).where((n) => n.isNotEmpty);
    return names.isEmpty ? null : names.join(' · ');
  }

  /// Converts this item into a row for the `menu_items` table. Its sizes and
  /// add-ons go into their own tables (see DatabaseService).
  ///
  /// SQLite has no true/false type, so `isAvailable` is saved as 1 or 0.
  /// `sortOrder` decides where the item shows in the grid.
  Map<String, Object?> toMap({required int sortOrder}) {
    return {
      'id': id,
      'name': name,
      'category_id': categoryId,
      'is_available': isAvailable ? 1 : 0,
      'sort_order': sortOrder,
    };
  }

  /// Builds a MenuItem from a `menu_items` row plus its sizes and add-on
  /// ids, which the database service reads from the other tables.
  ///
  /// Dart note: `as String` / `as int` tell Dart what type each value is,
  /// because database rows come back as `Object?` (could be anything).
  factory MenuItem.fromMap(
    Map<String, Object?> row, {
    required List<MenuSize> sizes,
    required List<String> addOnIds,
  }) {
    return MenuItem(
      id: row['id'] as String,
      name: row['name'] as String,
      categoryId: row['category_id'] as String,
      sizes: sizes,
      addOnIds: addOnIds,
      isAvailable: row['is_available'] == 1,
    );
  }
}

/// One size of a menu item and its price, e.g. "Large", ₱160.00.
class MenuSize {
  /// "Regular", "Large"... Empty when the item has only one size.
  final String name;

  /// Price in centavos. ₱160.00 is 16000.
  final int price;

  const MenuSize({required this.name, required this.price});

  /// A row for the `menu_item_sizes` table.
  Map<String, Object?> toMap({
    required String menuItemId,
    required int sortOrder,
  }) {
    return {
      'menu_item_id': menuItemId,
      'name': name,
      'price': price,
      'sort_order': sortOrder,
    };
  }

  factory MenuSize.fromMap(Map<String, Object?> row) {
    return MenuSize(name: row['name'] as String, price: row['price'] as int);
  }
}
