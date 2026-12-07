import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:pos_flutter/utils/recovery_code.dart';

void main() {
  test('a new code is 12 characters in groups of four, without 0/O/1/I', () {
    final random = Random(42);
    for (var i = 0; i < 200; i++) {
      final code = generateRecoveryCode(random: random);
      expect(code, matches(RegExp(r'^[A-Z2-9]{4}-[A-Z2-9]{4}-[A-Z2-9]{4}$')));
      expect(code, isNot(matches(RegExp('[01OI]'))));
      expect(isValidRecoveryCode(code), isTrue);
    }
  });

  test(
    'codes typed with spaces, dashes or small letters are the same code',
    () {
      expect(normalizeRecoveryCode('7kq4 m9tx-3wpa'), '7KQ4M9TX3WPA');
      expect(formatRecoveryCode('7kq4m9tx3wpa'), '7KQ4-M9TX-3WPA');
      expect(isValidRecoveryCode(' 7kq4-m9tx-3wpa '), isTrue);
    },
  );

  test('wrong length or characters are not valid', () {
    expect(isValidRecoveryCode('7KQ4-M9TX'), isFalse);
    expect(isValidRecoveryCode('7KQ4-M9TX-3WPA-X'), isFalse);
    // 0 and 1 are never used, so a code with them was copied wrong.
    expect(isValidRecoveryCode('7KQ4-M9TX-3WP0'), isFalse);
  });
}
