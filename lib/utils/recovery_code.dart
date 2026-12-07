import 'dart:math';

/// The owner's recovery code: a one-time code to write down, used to set a
/// new owner PIN if the owner forgets theirs. Looks like `7KQ4-M9TX-3WPA`.
///
/// - 12 characters from 32 letters and digits = 60 bits of randomness, far
///   too many to guess, unlike a PIN.
/// - No 0/O or 1/I, which are easy to mix up when copying by hand.
/// - Only a hash is stored (like the PINs), so it can't be read back: the
///   app shows it once, when it's made.

const String _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const int recoveryCodeLength = 12;

/// A new random code, formatted in groups of four: "7KQ4-M9TX-3WPA".
String generateRecoveryCode({Random? random}) {
  final rng = random ?? Random.secure();
  final characters = [
    for (var i = 0; i < recoveryCodeLength; i++)
      _alphabet[rng.nextInt(_alphabet.length)],
  ].join();
  return formatRecoveryCode(characters);
}

/// [code] as typed, made comparable: capitals only, without dashes and
/// spaces. "7kq4 m9tx-3wpa" → "7KQ4M9TX3WPA". This is what gets hashed.
String normalizeRecoveryCode(String code) =>
    code.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

/// "7KQ4M9TX3WPA" → "7KQ4-M9TX-3WPA".
String formatRecoveryCode(String code) {
  final clean = normalizeRecoveryCode(code);
  return [
    for (var i = 0; i < clean.length; i += 4)
      clean.substring(i, min(i + 4, clean.length)),
  ].join('-');
}

/// Whether [code] (as typed) has the right length and characters.
bool isValidRecoveryCode(String code) {
  final clean = normalizeRecoveryCode(code);
  return clean.length == recoveryCodeLength &&
      clean.split('').every(_alphabet.contains);
}
