import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:pos_flutter/utils/pin_hash.dart';

void main() {
  test('a hashed PIN verifies, a wrong PIN does not', () {
    final stored = createPinHash('482916', iterations: 1000);
    expect(verifyPinHash('482916', stored), isTrue);
    expect(verifyPinHash('482917', stored), isFalse);
    expect(verifyPinHash('48291', stored), isFalse);
    expect(verifyPinHash('', stored), isFalse);
  });

  test('the PIN itself is not stored, and the format is versioned', () {
    final stored = createPinHash('1234', iterations: 1000);
    expect(stored, isNot(contains('1234')));
    final parts = stored.split(r'$');
    expect(parts.length, 4);
    expect(parts[0], 'pbkdf2-sha256');
    expect(parts[1], '1000'); // rounds are kept with the hash
  });

  test('the same PIN gets a different salt (and hash) every time', () {
    final a = createPinHash('1234', iterations: 1000);
    final b = createPinHash('1234', iterations: 1000);
    expect(a, isNot(b));
    expect(verifyPinHash('1234', a), isTrue);
    expect(verifyPinHash('1234', b), isTrue);
  });

  test('same salt and PIN give the same hash (it is repeatable)', () {
    final a = createPinHash('1234', iterations: 1000, random: Random(7));
    final b = createPinHash('1234', iterations: 1000, random: Random(7));
    expect(a, b);
  });

  test('matches the PBKDF2-HMAC-SHA256 standard test vector', () {
    // From RFC 7914 §11: P="passwd", S="salt", c=1, dkLen=64. Our hash is
    // the first 32 bytes of that result. This proves _pbkdf2 is the real
    // algorithm, not a look-alike.
    const salt = 'c2FsdA=='; // "salt" in base64
    const expectedHex =
        '55ac046e56e3089fec1691c22544b605f94185216dde0465e68b9d57c20dacbc';
    final expected = [
      for (var i = 0; i < expectedHex.length; i += 2)
        int.parse(expectedHex.substring(i, i + 2), radix: 16),
    ];
    // Build the stored form by hand with the known salt and expected hash.
    final stored = 'pbkdf2-sha256\$1\$$salt\$${base64.encode(expected)}';
    expect(verifyPinHash('passwd', stored), isTrue);
  });

  test('damaged or unknown stored values never match', () {
    expect(verifyPinHash('1234', ''), isFalse);
    expect(verifyPinHash('1234', 'plain-text-1234'), isFalse);
    expect(verifyPinHash('1234', r'md5$1000$abc$def'), isFalse);
    expect(verifyPinHash('1234', r'pbkdf2-sha256$x$abc$def'), isFalse);
    expect(verifyPinHash('1234', r'pbkdf2-sha256$1000$!!!$???'), isFalse);
  });

  test('a valid PIN is 4 to 6 digits', () {
    expect(isValidPin('1234'), isTrue);
    expect(isValidPin('123456'), isTrue);
    expect(isValidPin('123'), isFalse);
    expect(isValidPin('1234567'), isFalse);
    expect(isValidPin('12a4'), isFalse);
    expect(isValidPin(' 1234'), isFalse);
  });
}
