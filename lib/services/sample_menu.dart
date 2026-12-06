import 'package:pos_flutter/models/menu_item.dart';

// SEED DATA: the starter coffee shop menu.
//
// This list is copied into the database the very first time the app is
// opened (see DatabaseService._onCreate). After that the app reads the menu
// from the database only, so changing this file does NOT change the menu on
// a device that already has a database. (Uninstall the app, or clear its
// storage, to start fresh.)
//
// Items keep this order in the grid, and categories appear as tabs in the
// order they first show up here.

/// Prices are in centavos: 14000 means ₱140.00.
// dart format off
const List<MenuItem> sampleMenu = [
  // Coffee
  MenuItem(id: 'cof-americano', name: 'Americano', price: 12000, category: 'Coffee'),
  MenuItem(id: 'cof-latte', name: 'Café Latte', price: 14000, category: 'Coffee'),
  MenuItem(id: 'cof-spanish', name: 'Spanish Latte', price: 15500, category: 'Coffee'),
  MenuItem(id: 'cof-caramel', name: 'Caramel Macchiato', price: 16000, category: 'Coffee'),

  // Non-Coffee
  MenuItem(id: 'nc-matcha', name: 'Matcha Latte', price: 15000, category: 'Non-Coffee'),
  MenuItem(id: 'nc-chocolate', name: 'Iced Chocolate', price: 13000, category: 'Non-Coffee'),
  MenuItem(id: 'nc-strawberry', name: 'Strawberry Milk', price: 14000, category: 'Non-Coffee'),

  // Pastries
  MenuItem(id: 'pas-ensaymada', name: 'Ensaymada', price: 6500, category: 'Pastries'),
  MenuItem(id: 'pas-banana', name: 'Banana Bread', price: 7500, category: 'Pastries'),
  MenuItem(id: 'pas-muffin', name: 'Blueberry Muffin', price: 8500, category: 'Pastries'),

  // Add-ons
  MenuItem(id: 'add-shot', name: 'Extra Espresso Shot', price: 3000, category: 'Add-ons'),
  MenuItem(id: 'add-oat', name: 'Oat Milk', price: 3500, category: 'Add-ons'),
  MenuItem(id: 'add-syrup', name: 'Vanilla Syrup', price: 2000, category: 'Add-ons'),
];
// dart format on
