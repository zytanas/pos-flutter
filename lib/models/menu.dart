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
