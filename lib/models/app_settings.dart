import 'package:pos_flutter/config/store_settings.dart';
import 'package:pos_flutter/models/store_info.dart';

/// The receipt paper the store's printer uses. [columns] is how many
/// characters fit on one line with the printer's standard font.
enum PaperWidth {
  mm58('58', '58mm', 32),
  mm80('80', '80mm', 48);

  const PaperWidth(this.dbValue, this.label, this.columns);

  /// What is saved in the database.
  final String dbValue;

  /// Shown on screen: "58mm".
  final String label;

  final int columns;

  /// The width saved as [value]; 58mm if it's missing or unknown.
  static PaperWidth fromDbValue(String? value) {
    return values.firstWhere(
      (width) => width.dbValue == value,
      orElse: () => PaperWidth.mm58,
    );
  }
}

/// How receipts look: Settings → Receipt.
class ReceiptSettings {
  static const int maxFooterLength = 120;

  /// The last line of the receipt, e.g. "Thank you!" or "Salamat po!".
  final String footer;

  /// Print the store address / contact number under the store name.
  final bool showAddress;
  final bool showContact;

  final PaperWidth paperWidth;

  const ReceiptSettings({
    required this.footer,
    this.showAddress = true,
    this.showContact = true,
    this.paperWidth = PaperWidth.mm58,
  });

  ReceiptSettings copyWith({
    String? footer,
    bool? showAddress,
    bool? showContact,
    PaperWidth? paperWidth,
  }) {
    return ReceiptSettings(
      footer: footer ?? this.footer,
      showAddress: showAddress ?? this.showAddress,
      showContact: showContact ?? this.showContact,
      paperWidth: paperWidth ?? this.paperWidth,
    );
  }

  // Value comparison, see the note in StoreInfo.
  @override
  bool operator ==(Object other) {
    return other is ReceiptSettings &&
        other.footer == footer &&
        other.showAddress == showAddress &&
        other.showContact == showContact &&
        other.paperWidth == paperWidth;
  }

  @override
  int get hashCode => Object.hash(footer, showAddress, showContact, paperWidth);
}

/// Every setting the owner can change in the Settings tab (more are added
/// in the next steps of phase 9).
///
/// Saved in the database's `app_settings` table as key/value text, one row
/// per setting: see [toMap] and [AppSettings.fromMap]. A setting that was
/// never saved gets its default from lib/config/store_settings.dart.
class AppSettings {
  // The keys in `app_settings`. Never rename one: tablets already have
  // values saved under these names. (The owner PIN also lives in that
  // table, under its own key, but is not part of AppSettings.)
  static const String storeNameKey = 'store_name';
  static const String storeAddressKey = 'store_address';
  static const String storeContactKey = 'store_contact';
  static const String storeTinKey = 'store_tin';
  static const String receiptFooterKey = 'receipt_footer';
  static const String receiptShowAddressKey = 'receipt_show_address';
  static const String receiptShowContactKey = 'receipt_show_contact';
  static const String receiptPaperWidthKey = 'receipt_paper_width';
  static const String vatRegisteredKey = 'vat_registered';

  final StoreInfo store;
  final ReceiptSettings receipt;

  /// True for a VAT-registered business (Settings → Discounts & VAT). It
  /// changes the Senior/PWD discount: VAT is removed before the 20% (see
  /// calculateSeniorPwdDiscount in utils/checkout_math.dart). Off by
  /// default.
  final bool vatRegistered;

  const AppSettings({
    required this.store,
    required this.receipt,
    this.vatRegistered = false,
  });

  /// The settings of a new install, before the owner changes anything.
  static const AppSettings defaults = AppSettings(
    store: defaultStoreInfo,
    receipt: defaultReceiptSettings,
  );

  AppSettings copyWith({
    StoreInfo? store,
    ReceiptSettings? receipt,
    bool? vatRegistered,
  }) {
    return AppSettings(
      store: store ?? this.store,
      receipt: receipt ?? this.receipt,
      vatRegistered: vatRegistered ?? this.vatRegistered,
    );
  }

  /// The settings as rows for `app_settings`. Everything is saved as text,
  /// so true/false become '1'/'0'.
  Map<String, String> toMap() {
    return {
      storeNameKey: store.name,
      storeAddressKey: store.address,
      storeContactKey: store.contact,
      storeTinKey: store.tin,
      receiptFooterKey: receipt.footer,
      receiptShowAddressKey: receipt.showAddress ? '1' : '0',
      receiptShowContactKey: receipt.showContact ? '1' : '0',
      receiptPaperWidthKey: receipt.paperWidth.dbValue,
      vatRegisteredKey: vatRegistered ? '1' : '0',
    };
  }

  /// Reads the settings from the rows of `app_settings`. Missing keys keep
  /// their default, and keys that aren't settings (the owner PIN) are
  /// ignored.
  factory AppSettings.fromMap(Map<String, String> map) {
    const store = defaultStoreInfo;
    const receipt = defaultReceiptSettings;

    bool readBool(String key, bool fallback) {
      final value = map[key];
      return value == null ? fallback : value == '1';
    }

    return AppSettings(
      store: StoreInfo(
        name: map[storeNameKey] ?? store.name,
        address: map[storeAddressKey] ?? store.address,
        contact: map[storeContactKey] ?? store.contact,
        tin: map[storeTinKey] ?? store.tin,
      ),
      receipt: ReceiptSettings(
        footer: map[receiptFooterKey] ?? receipt.footer,
        showAddress: readBool(receiptShowAddressKey, receipt.showAddress),
        showContact: readBool(receiptShowContactKey, receipt.showContact),
        paperWidth: map.containsKey(receiptPaperWidthKey)
            ? PaperWidth.fromDbValue(map[receiptPaperWidthKey])
            : receipt.paperWidth,
      ),
      vatRegistered: readBool(
        vatRegisteredKey,
        AppSettings.defaults.vatRegistered,
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is AppSettings &&
        other.store == store &&
        other.receipt == receipt &&
        other.vatRegistered == vatRegistered;
  }

  @override
  int get hashCode => Object.hash(store, receipt, vatRegistered);
}
