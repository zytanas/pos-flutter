import 'package:flutter_test/flutter_test.dart';

import 'package:pos_flutter/utils/reorder.dart';

void main() {
  const all = ['americano', 'ensaymada', 'latte', 'croissant', 'mocha'];
  const coffees = ['americano', 'latte', 'mocha'];

  test('moving within a category leaves the other items in place', () {
    // Mocha (2) to the top of Coffee (0).
    expect(moveWithinVisible(all, coffees, 2, 0), [
      'mocha',
      'ensaymada',
      'americano',
      'croissant',
      'latte',
    ]);
  });

  test('moving down', () {
    // Americano (0) to the bottom of Coffee (2).
    expect(moveWithinVisible(all, coffees, 0, 2), [
      'latte',
      'ensaymada',
      'mocha',
      'croissant',
      'americano',
    ]);
  });

  test('with everything visible it is a plain move', () {
    expect(moveWithinVisible(all, all, 4, 1), [
      'americano',
      'mocha',
      'ensaymada',
      'latte',
      'croissant',
    ]);
  });

  test('dropping in the same place changes nothing', () {
    expect(moveWithinVisible(all, coffees, 1, 1), all);
  });
}
