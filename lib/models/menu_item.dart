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
}
