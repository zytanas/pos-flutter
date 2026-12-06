import 'package:pos_flutter/models/add_on.dart';
import 'package:pos_flutter/models/menu.dart';
import 'package:pos_flutter/models/menu_category.dart';
import 'package:pos_flutter/models/menu_item.dart';

// SEED DATA: the starter coffee shop menu (matches the designs).
//
// This menu is copied into the database the very first time the app is
// opened (see DatabaseService._onCreate). After that the app reads the menu
// from the database only, so changing this file does NOT change the menu on
// a device that already has a database. (Uninstall the app, or clear its
// storage, to start fresh.) The owner edits the real menu in Menu
// management.
//
// Categories, items and add-ons keep the order they have here.
// Prices are in centavos: 14000 means ₱140.00.

const _coffee = 'coffee';
const _nonCoffee = 'non-coffee';
const _pastries = 'pastries';

const _extraShot = 'addon-shot';
const _oatMilk = 'addon-oat';
const _vanilla = 'addon-vanilla';
const _warmed = 'addon-warmed';

/// A drink sold in Regular and Large.
MenuItem _drink(
  String id,
  String name,
  String categoryId, {
  required int regular,
  required int large,
  required List<String> addOns,
}) {
  return MenuItem(
    id: id,
    name: name,
    categoryId: categoryId,
    sizes: [
      MenuSize(name: 'Regular', price: regular),
      MenuSize(name: 'Large', price: large),
    ],
    addOnIds: addOns,
  );
}

/// A pastry: one size (no size name), can be warmed.
MenuItem _pastry(String id, String name, {required int price}) {
  return MenuItem(
    id: id,
    name: name,
    categoryId: _pastries,
    sizes: [MenuSize(name: '', price: price)],
    addOnIds: const [_warmed],
  );
}

const _coffeeAddOns = [_extraShot, _oatMilk, _vanilla];
const _nonCoffeeAddOns = [_oatMilk, _vanilla];

// Dart note: `final` (not `const`) because the list is built by calling the
// helper functions above, which Dart can't run at compile time.
// dart format off
final Menu sampleMenu = Menu(
  categories: const [
    MenuCategory(id: _coffee, name: 'Coffee'),
    MenuCategory(id: _nonCoffee, name: 'Non-Coffee'),
    MenuCategory(id: _pastries, name: 'Pastries'),
  ],
  items: [
    _drink('cof-americano', 'Americano', _coffee, regular: 12000, large: 14000, addOns: _coffeeAddOns),
    _drink('cof-latte', 'Café Latte', _coffee, regular: 14000, large: 16000, addOns: _coffeeAddOns),
    _drink('cof-spanish', 'Spanish Latte', _coffee, regular: 16000, large: 18000, addOns: _coffeeAddOns),
    _drink('cof-caramel', 'Caramel Macchiato', _coffee, regular: 16500, large: 18500, addOns: _coffeeAddOns),
    _drink('cof-cappuccino', 'Cappuccino', _coffee, regular: 14000, large: 16000, addOns: _coffeeAddOns),
    _drink('cof-mocha', 'Mocha', _coffee, regular: 15500, large: 17500, addOns: _coffeeAddOns),

    _drink('nc-matcha', 'Matcha Latte', _nonCoffee, regular: 16500, large: 18500, addOns: _nonCoffeeAddOns),
    _drink('nc-chocolate', 'Dark Chocolate', _nonCoffee, regular: 13000, large: 15000, addOns: _nonCoffeeAddOns),
    _drink('nc-strawberry', 'Strawberry Milk', _nonCoffee, regular: 14500, large: 16500, addOns: _nonCoffeeAddOns),

    _pastry('pas-ensaymada', 'Ensaymada', price: 6500),
    _pastry('pas-croissant', 'Butter Croissant', price: 9500),
    _pastry('pas-banana', 'Banana Bread', price: 8500),
  ],
  addOns: const [
    AddOn(id: _extraShot, name: 'Extra shot', price: 4000),
    AddOn(id: _oatMilk, name: 'Oat milk', price: 3500),
    AddOn(id: _vanilla, name: 'Vanilla syrup', price: 2500),
    AddOn(id: _warmed, name: 'Warmed', price: 0),
  ],
);
// dart format on
