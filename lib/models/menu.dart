import 'package:pos_flutter/models/add_on.dart';
import 'package:pos_flutter/models/menu_category.dart';
import 'package:pos_flutter/models/menu_item.dart';

/// The whole menu as loaded from the database: categories, items and the
/// shared add-on list, each already in the owner's order.
class Menu {
  final List<MenuCategory> categories;
  final List<MenuItem> items;
  final List<AddOn> addOns;

  const Menu({
    required this.categories,
    required this.items,
    required this.addOns,
  });

  /// A menu with nothing in it, used before loading finishes.
  static const Menu empty = Menu(categories: [], items: [], addOns: []);

  /// A copy with some parts replaced, e.g. `menu.copyWith(items: newOrder)`.
  ///
  /// Dart note: objects here are never changed in place (all fields are
  /// `final`). To "change" one you make a copy with new values, like
  /// `{...menu, items: newOrder}` in JS. `??` means "if null, use this".
  Menu copyWith({
    List<MenuCategory>? categories,
    List<MenuItem>? items,
    List<AddOn>? addOns,
  }) {
    return Menu(
      categories: categories ?? this.categories,
      items: items ?? this.items,
      addOns: addOns ?? this.addOns,
    );
  }

  /// The name of the category with this id, or '' if there is none.
  String categoryName(String categoryId) {
    for (final category in categories) {
      if (category.id == categoryId) return category.name;
    }
    return '';
  }

  /// The add-ons [item] allows, in the shared list's order.
  List<AddOn> addOnsFor(MenuItem item) {
    return addOns.where((addOn) => item.addOnIds.contains(addOn.id)).toList();
  }
}
