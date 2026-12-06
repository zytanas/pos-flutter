/// Something a customer can add to an item, e.g. "Oat milk +₱35".
///
/// The shop keeps one shared list of add-ons; each menu item says which of
/// them it allows (an Americano allows "Extra shot", a croissant doesn't).
/// A price of 0 is fine, for free requests like "Warmed".
class AddOn {
  final String id;
  final String name;

  /// Price in centavos, added to the item's price. ₱35.00 is 3500.
  final int price;

  const AddOn({required this.id, required this.name, required this.price});

  /// A row for the `add_ons` table. `sortOrder` is its position in lists.
  Map<String, Object?> toMap({required int sortOrder}) {
    return {'id': id, 'name': name, 'price': price, 'sort_order': sortOrder};
  }

  factory AddOn.fromMap(Map<String, Object?> row) {
    return AddOn(
      id: row['id'] as String,
      name: row['name'] as String,
      price: row['price'] as int,
    );
  }
}
