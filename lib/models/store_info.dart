/// The store's details, printed at the top of every receipt. The owner edits
/// them in Settings → Store info; they're saved in the database (see
/// AppSettings).
class StoreInfo {
  /// Longest values the fields accept. Long text still wraps on the
  /// receipt; these just stop a pasted paragraph from filling the slip.
  static const int maxNameLength = 40;
  static const int maxAddressLength = 120;
  static const int maxContactLength = 40;
  static const int maxTinLength = 20;

  final String name;
  final String address;

  /// Phone number, email or Facebook page: whatever the store wants shown.
  final String contact;

  /// The BIR Tax Identification Number, e.g. "123-456-789-000". Optional:
  /// empty means none is printed.
  final String tin;

  const StoreInfo({
    required this.name,
    required this.address,
    required this.contact,
    this.tin = '',
  });

  StoreInfo copyWith({
    String? name,
    String? address,
    String? contact,
    String? tin,
  }) {
    return StoreInfo(
      name: name ?? this.name,
      address: address ?? this.address,
      contact: contact ?? this.contact,
      tin: tin ?? this.tin,
    );
  }

  /// Dart note: by default `==` on objects checks "is it the very same
  /// object", like `===` in JS. Overriding it compares the values instead,
  /// so the Settings screen can tell whether anything was changed. When
  /// `==` is overridden, `hashCode` must be too (Dart uses it in Sets and
  /// Maps); `Object.hash` combines the fields into one number.
  @override
  bool operator ==(Object other) {
    return other is StoreInfo &&
        other.name == name &&
        other.address == address &&
        other.contact == contact &&
        other.tin == tin;
  }

  @override
  int get hashCode => Object.hash(name, address, contact, tin);

  // ---------- Checks for the Store info form ----------
  //
  // Dart note: `static` functions belong to the class (StoreInfo.nameError)
  // and don't need a StoreInfo object. They return the error message to
  // show under the field, or null when the value is fine.

  static String? nameError(String name) {
    if (name.trim().isEmpty) return 'Enter the store name.';
    return null;
  }

  /// A TIN is optional. When given, it must be 9 digits, or 12 or 14 with
  /// the branch code (e.g. 123-456-789-000 or 123-456-789-00000). Dashes
  /// and spaces are allowed between the digits.
  static String? tinError(String tin) {
    final trimmed = tin.trim();
    if (trimmed.isEmpty) return null;
    if (!RegExp(r'^[0-9][0-9\- ]*$').hasMatch(trimmed)) {
      return 'Use digits and dashes only, e.g. 123-456-789-000.';
    }
    final digitCount = trimmed.replaceAll(RegExp(r'[^0-9]'), '').length;
    if (digitCount != 9 && digitCount != 12 && digitCount != 14) {
      return 'A TIN has 9 digits, or 12 or 14 with the branch code.';
    }
    return null;
  }
}
