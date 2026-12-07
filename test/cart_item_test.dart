import 'package:flutter_test/flutter_test.dart';

import 'package:pos_flutter/models/add_on.dart';
import 'package:pos_flutter/models/cart_item.dart';
import 'package:pos_flutter/models/menu_item.dart';
import 'package:pos_flutter/models/sale.dart';
import 'package:pos_flutter/utils/currency.dart';

const regular = MenuSize(name: 'Regular', price: 14000);
const large = MenuSize(name: 'Large', price: 16000);
const oatMilk = AddOn(id: 'oat', name: 'Oat milk', price: 3500);
const extraShot = AddOn(id: 'shot', name: 'Extra shot', price: 4000);
const warmed = AddOn(id: 'warm', name: 'Warmed', price: 0);

const latte = MenuItem(
  id: 'latte',
  name: 'Café Latte',
  categoryId: 'coffee',
  sizes: [regular, large],
  addOnIds: ['oat', 'shot'],
);
const ensaymada = MenuItem(
  id: 'ensaymada',
  name: 'Ensaymada',
  categoryId: 'pastries',
  sizes: [MenuSize(name: '', price: 6500)],
);

void main() {
  group('CartItem', () {
    test('price of one is the size plus its add-ons', () {
      final line = CartItem(
        menuItem: latte,
        size: large,
        addOns: const [oatMilk, extraShot],
        quantity: 2,
      );
      expect(line.unitPrice, 23500); // 160 + 35 + 40
      expect(line.lineTotal, 47000);
    });

    test('options summary: size, priced add-ons, free add-ons', () {
      expect(
        CartItem(
          menuItem: latte,
          size: large,
          addOns: const [oatMilk, warmed],
        ).optionsSummary,
        'Large · Oat milk +₱35 · Warmed',
      );
      // A one-size item without add-ons has nothing to show.
      expect(
        CartItem(
          menuItem: ensaymada,
          size: ensaymada.defaultSize,
        ).optionsSummary,
        '',
      );
    });

    test('same choice means same item, size and add-ons in any order', () {
      final line = CartItem(
        menuItem: latte,
        size: large,
        addOns: const [oatMilk, extraShot],
      );
      expect(
        line.hasSameChoice(latte, large, const [extraShot, oatMilk]),
        true,
      );
      expect(
        line.hasSameChoice(latte, regular, const [oatMilk, extraShot]),
        false,
      );
      expect(line.hasSameChoice(latte, large, const [oatMilk]), false);
      expect(
        line.hasSameChoice(ensaymada, large, const [oatMilk, extraShot]),
        false,
      );
    });

    test('becomes a sale line with the size and add-ons copied', () {
      final saleItem = SaleItem.fromCartItem(
        CartItem(
          menuItem: latte,
          size: large,
          addOns: const [oatMilk],
          quantity: 3,
        ),
      );
      expect(saleItem.sizeName, 'Large');
      expect(saleItem.addOns.single.name, 'Oat milk');
      expect(saleItem.addOns.single.price, 3500);
      expect(saleItem.unitPrice, 19500);
      expect(saleItem.lineTotal, 58500);

      // One-size items are saved without a size name.
      final pastry = SaleItem.fromCartItem(
        CartItem(menuItem: ensaymada, size: ensaymada.defaultSize),
      );
      expect(pastry.sizeName, isNull);
    });
  });

  group('MenuItem', () {
    test('has options when it has 2+ sizes or any add-ons', () {
      expect(latte.hasOptions, isTrue);
      expect(ensaymada.hasOptions, isFalse);
      expect(
        const MenuItem(
          id: 'x',
          name: 'Banana Bread',
          categoryId: 'pastries',
          sizes: [MenuSize(name: '', price: 8500)],
          addOnIds: ['warm'],
        ).hasOptions,
        isTrue,
      );
    });
  });

  test('formatPesoCompact drops .00 only for whole pesos', () {
    expect(formatPesoCompact(3500), '₱35');
    expect(formatPesoCompact(100000), '₱1,000');
    expect(formatPesoCompact(3550), '₱35.50');
    expect(formatPesoCompact(0), '₱0');
  });

  test('a sold line shows its options the same way as the cart', () {
    final cartItem = CartItem(
      menuItem: latte,
      size: large,
      addOns: const [oatMilk, warmed],
    );
    final saleItem = SaleItem.fromCartItem(cartItem);
    expect(saleItem.optionsSummary, 'Large · Oat milk +₱35 · Warmed');
    expect(saleItem.optionsSummary, cartItem.optionsSummary);

    // One-size item without add-ons: nothing to show.
    expect(
      SaleItem.fromCartItem(
        CartItem(menuItem: ensaymada, size: ensaymada.defaultSize),
      ).optionsSummary,
      '',
    );
  });
}
