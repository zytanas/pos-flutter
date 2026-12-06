/// A menu category, e.g. "Coffee". Categories become the tabs on the order
/// screen, in the order the owner sets in Menu management.
///
/// Named `MenuCategory` (not `Category`) because Flutter already has a
/// class called `Category`, and two classes with the same name would clash.
class MenuCategory {
  /// A fixed id, so renaming a category never breaks its items' link to it.
  final String id;
  final String name;

  const MenuCategory({required this.id, required this.name});

  /// A row for the `categories` table. `sortOrder` is its tab position.
  Map<String, Object?> toMap({required int sortOrder}) {
    return {'id': id, 'name': name, 'sort_order': sortOrder};
  }

  factory MenuCategory.fromMap(Map<String, Object?> row) {
    return MenuCategory(id: row['id'] as String, name: row['name'] as String);
  }
}
