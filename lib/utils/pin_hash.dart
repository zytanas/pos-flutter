import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Turning a PIN into something safe to store, and checking a PIN against
/// it. The PIN itself is never saved.
///
/// HOW IT WORKS
/// - A random "salt" (16 random bytes) is mixed into each PIN, so two shops
///   with the PIN 1234 store completely different values.
/// - PBKDF2 runs SHA-256 [pinHashIterations] times over the PIN and salt. A
///   single SHA-256 takes microseconds; 100,000 rounds take about a third of
///   a second, which is nothing for the owner but makes trying every PIN
///   much slower for someone who copies the database file.
/// - What's stored is one line of text:
///   `pbkdf2-sha256$100000$<salt>$<hash>` (salt and hash in base64). The
///   number of rounds is stored too, so a later version can raise it
///   without breaking PINs already saved.
///
/// Honest limit: a 4–6 digit PIN has at most a million combinations, so
/// this slows down, but can't stop, someone who has the database file. It
/// does stop anyone reading the PIN from the file, and the PIN screen
/// limits how fast someone can guess at the tablet.

/// Rounds of hashing for new PINs.
const int pinHashIterations = 100000;

const String _scheme = 'pbkdf2-sha256';

/// True for 4 to 6 digits, nothing else.
bool isValidPin(String pin) => RegExp(r'^\d{4,6}$').hasMatch(pin);

/// Hashes [pin] with a new random salt, ready to store.
///
/// [random] and [iterations] can be changed by tests (fewer rounds keep
/// tests fast); the app uses the defaults.
String createPinHash(
  String pin, {
  int iterations = pinHashIterations,
  Random? random,
}) {
  // Random.secure() uses the operating system's cryptographic randomness,
  // unlike Random(), which is predictable.
  final rng = random ?? Random.secure();
  final salt = [for (var i = 0; i < 16; i++) rng.nextInt(256)];
  final hash = _pbkdf2(utf8.encode(pin), salt, iterations);
  return '$_scheme\$$iterations\$${base64.encode(salt)}\$'
      '${base64.encode(hash)}';
}

/// Whether [pin] matches [stored] (made by [createPinHash]). A damaged or
/// unknown [stored] value never matches.
bool verifyPinHash(String pin, String stored) {
  final parts = stored.split(r'$');
  if (parts.length != 4 || parts[0] != _scheme) return false;
  final iterations = int.tryParse(parts[1]);
  if (iterations == null || iterations < 1) return false;

  final List<int> salt;
  final List<int> expected;
  try {
    salt = base64.decode(parts[2]);
    expected = base64.decode(parts[3]);
  } on FormatException {
    return false;
  }

  final actual = _pbkdf2(utf8.encode(pin), salt, iterations);
  return _sameBytes(actual, expected);
}

/// PBKDF2 with HMAC-SHA256 (the standard "RFC 8018" recipe), producing one
/// 32-byte block, which is all we need.
List<int> _pbkdf2(List<int> password, List<int> salt, int iterations) {
  final hmac = Hmac(sha256, password);
  // Block number 1, as 4 bytes, goes after the salt.
  var block = hmac.convert([...salt, 0, 0, 0, 1]).bytes;
  final result = List<int>.of(block);
  for (var i = 1; i < iterations; i++) {
    block = hmac.convert(block).bytes;
    for (var j = 0; j < result.length; j++) {
      // `^` is XOR, the same as in JS.
      result[j] ^= block[j];
    }
  }
  return result;
}

/// Compares every byte even after a difference is found, so the time it
/// takes doesn't hint at how much of a guess was right.
bool _sameBytes(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  var difference = 0;
  for (var i = 0; i < a.length; i++) {
    difference |= a[i] ^ b[i];
  }
  return difference == 0;
}
