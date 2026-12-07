import 'package:pos_flutter/models/app_settings.dart';
import 'package:pos_flutter/models/menu_item.dart';
import 'package:pos_flutter/utils/currency.dart';

/// Helpers that describe a menu change in a short line for the activity
/// log, e.g. "Café Latte: Regular ₱140.00 → ₱150.00".
///
/// They are plain functions (no database) so they are easy to test.

/// "Regular ₱120.00, Large ₱140.00", or "₱65.00" for a one-size item.
String describeSizes(List<MenuSize> sizes) {
  return sizes
      .map((size) => '${_sizeLabel(size)}${formatPeso(size.price)}')
      .join(', ');
}

/// "Regular " for a named size, "" for the single unnamed size.
String _sizeLabel(MenuSize size) => size.name.isEmpty ? '' : '${size.name} ';

/// The price changes between [before] and [after], or null if no price
/// changed. Sizes are matched by name; added or removed sizes are not price
/// changes (see [describeItemEdits]).
String? describePriceChanges(MenuItem before, MenuItem after) {
  // Dart note: `{for (...) key: value}` builds a Map in one go, like
  // `Object.fromEntries(...)` in JS.
  final oldPrices = {for (final size in before.sizes) size.name: size.price};
  final changes = <String>[];
  for (final size in after.sizes) {
    final oldPrice = oldPrices[size.name]; // null if the size is new
    if (oldPrice != null && oldPrice != size.price) {
      changes.add(
        '${_sizeLabel(size)}${formatPeso(oldPrice)} → '
        '${formatPeso(size.price)}',
      );
    }
  }
  if (changes.isEmpty) return null;
  return '${after.name}: ${changes.join(', ')}';
}

/// Everything else that changed between [before] and [after] (name,
/// category, sizes, add-ons), or null if nothing did. [categoryName] turns a
/// category id into its name.
String? describeItemEdits(
  MenuItem before,
  MenuItem after, {
  required String Function(String categoryId) categoryName,
}) {
  final changes = <String>[];
  if (before.name != after.name) {
    changes.add('renamed from "${before.name}"');
  }
  if (before.categoryId != after.categoryId) {
    changes.add(
      'category ${categoryName(before.categoryId)} → '
      '${categoryName(after.categoryId)}',
    );
  }
  final oldSizes = _sizeNames(before);
  final newSizes = _sizeNames(after);
  if (oldSizes != newSizes) {
    changes.add('sizes $oldSizes → $newSizes');
  }
  // Dart note: `toSet()` drops the order, so picking the same add-ons in
  // a different order doesn't count as a change.
  final oldAddOns = before.addOnIds.toSet();
  final newAddOns = after.addOnIds.toSet();
  if (oldAddOns.length != newAddOns.length ||
      !oldAddOns.containsAll(newAddOns)) {
    changes.add('add-ons changed');
  }
  if (changes.isEmpty) return null;
  return '${after.name}: ${changes.join('; ')}';
}

/// What changed between two versions of the settings, for the activity
/// log, or null if nothing did:
///
///   Store name: "Your Store Name" → "Kape Kanto"; Paper width: 58mm → 80mm
///
/// Text values are quoted so a blank one is visible as "".
String? describeSettingsChanges(AppSettings before, AppSettings after) {
  final changes = <String>[];

  void text(String label, String oldValue, String newValue) {
    if (oldValue != newValue) changes.add('$label: "$oldValue" → "$newValue"');
  }

  void onOff(String label, bool oldValue, bool newValue) {
    String word(bool value) => value ? 'on' : 'off';
    if (oldValue != newValue) {
      changes.add('$label: ${word(oldValue)} → ${word(newValue)}');
    }
  }

  final (oldStore, newStore) = (before.store, after.store);
  text('Store name', oldStore.name, newStore.name);
  text('Address', oldStore.address, newStore.address);
  text('Contact number', oldStore.contact, newStore.contact);
  text('TIN', oldStore.tin, newStore.tin);

  final (oldReceipt, newReceipt) = (before.receipt, after.receipt);
  text('Receipt footer', oldReceipt.footer, newReceipt.footer);
  onOff('Show address', oldReceipt.showAddress, newReceipt.showAddress);
  onOff('Show contact', oldReceipt.showContact, newReceipt.showContact);
  if (oldReceipt.paperWidth != newReceipt.paperWidth) {
    changes.add(
      'Paper width: ${oldReceipt.paperWidth.label} → '
      '${newReceipt.paperWidth.label}',
    );
  }

  onOff('VAT-registered', before.vatRegistered, after.vatRegistered);

  if (changes.isEmpty) return null;
  return changes.join('; ');
}

/// "Regular · Large", or "one size" for an item with a single unnamed size.
String _sizeNames(MenuItem item) {
  final names = item.sizes.map((size) => size.name).where((n) => n.isNotEmpty);
  return names.isEmpty ? 'one size' : names.join(' · ');
}
