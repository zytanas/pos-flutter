import 'package:pos_flutter/models/menu_item.dart';

// TEMPORARY: a hardcoded coffee shop menu for phase 1.
// In phase 2 this will be replaced by menu data loaded from the local
// database (database_service.dart).

/// Categories in the order they appear as tabs (after "All").
const List<String> sampleCategories = [
  'Coffee',
  'Non-Coffee',
  'Pastries',
  'Add-ons',
];

/// Prices are in centavos: 14000 means ₱140.00.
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
