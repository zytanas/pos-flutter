/// One item on the menu, e.g. "Café Latte, ₱140.00, Coffee".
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

  /// Price in centavos. ₱140.00 is 14000.
  final int price;

  /// Category name, e.g. "Coffee". A plain String (not a fixed list) because
  /// the owner will be able to add their own categories in a later phase.
  final String category;

  // Dart note: the curly braces make these *named* parameters, so you call it
  // like `MenuItem(id: 'x', name: 'y', ...)`, similar to passing an options
  // object in JS. `required` means you can't leave one out.
  // `this.id` assigns the argument straight to the field.
  const MenuItem({
    required this.id,
    required this.name,
    required this.price,
    required this.category,
  });

  /// Converts this item into a row for the `menu_items` table.
  ///
  /// SQLite works with maps of column name → value. The keys use
  /// snake_case because that is the usual style for SQL column names.
  /// `sortOrder` decides where the item shows in the grid.
  Map<String, Object?> toMap({required int sortOrder}) {
    return {
      'id': id,
      'name': name,
      'price': price,
      'category': category,
      'sort_order': sortOrder,
    };
  }

  /// Builds a MenuItem from a `menu_items` row.
  ///
  /// Dart note: `as String` / `as int` tell Dart what type each value is,
  /// because database rows come back as `Object?` (could be anything).
  factory MenuItem.fromMap(Map<String, Object?> row) {
    return MenuItem(
      id: row['id'] as String,
      name: row['name'] as String,
      price: row['price'] as int,
      category: row['category'] as String,
    );
  }
}
