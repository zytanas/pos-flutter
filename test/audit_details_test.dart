import 'package:flutter_test/flutter_test.dart';

import 'package:pos_flutter/models/menu_item.dart';
import 'package:pos_flutter/services/audit_details.dart';

void main() {
  const latte = MenuItem(
    id: 'cof-latte',
    name: 'Latte',
    categoryId: 'coffee',
    sizes: [
      MenuSize(name: 'Regular', price: 14000),
      MenuSize(name: 'Large', price: 16000),
    ],
    addOnIds: ['addon-oat', 'addon-shot'],
  );
  const categories = {'coffee': 'Coffee', 'non-coffee': 'Non-Coffee'};
  String categoryName(String id) => categories[id]!;

  test('describeSizes lists sizes, or just the price for one size', () {
    expect(describeSizes(latte.sizes), 'Regular ₱140.00, Large ₱160.00');
    expect(describeSizes(const [MenuSize(name: '', price: 6500)]), '₱65.00');
  });

  test('price changes are matched by size name', () {
    final changed = latte.copyWith(
      sizes: const [
        MenuSize(name: 'Regular', price: 15000),
        MenuSize(name: 'Large', price: 16000), // same
        MenuSize(name: 'XL', price: 18000), // new: not a price change
      ],
    );
    expect(
      describePriceChanges(latte, changed),
      'Latte: Regular ₱140.00 → ₱150.00',
    );
    expect(describePriceChanges(latte, latte), isNull);

    // A one-size item has no size name to show.
    const pandesal = MenuItem(
      id: 'p',
      name: 'Pandesal',
      categoryId: 'pastries',
      sizes: [MenuSize(name: '', price: 1000)],
    );
    expect(
      describePriceChanges(
        pandesal,
        pandesal.copyWith(sizes: const [MenuSize(name: '', price: 1200)]),
      ),
      'Pandesal: ₱10.00 → ₱12.00',
    );
  });

  test('other edits: name, category, sizes and add-ons', () {
    final changed = latte.copyWith(
      name: 'Café Latte',
      categoryId: 'non-coffee',
      sizes: const [MenuSize(name: 'Regular', price: 14000)],
      addOnIds: const ['addon-oat'],
    );
    expect(
      describeItemEdits(latte, changed, categoryName: categoryName),
      'Café Latte: renamed from "Latte"; category Coffee → Non-Coffee; '
      'sizes Regular · Large → Regular; add-ons changed',
    );
  });

  test('only a price change, or add-ons in another order, is no edit', () {
    final priceOnly = latte.copyWith(
      sizes: const [
        MenuSize(name: 'Regular', price: 99900),
        MenuSize(name: 'Large', price: 99900),
      ],
    );
    expect(
      describeItemEdits(latte, priceOnly, categoryName: categoryName),
      isNull,
    );
    final reordered = latte.copyWith(
      addOnIds: const ['addon-shot', 'addon-oat'],
    );
    expect(
      describeItemEdits(latte, reordered, categoryName: categoryName),
      isNull,
    );
  });
}
