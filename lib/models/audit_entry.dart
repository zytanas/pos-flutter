/// The role someone acted in. The owner proves it with the owner PIN
/// (owner mode, or approving a void); everyone else acts as a cashier.
///
/// This is the role, not the person: who was signed in is saved
/// separately (AuditEntry.cashierId), so a void approved by the owner while
/// Ana is signed in shows both. A wrong PIN is logged as [cashier]: whoever
/// typed it hadn't proved they were the owner.
enum AuditActor {
  owner('owner', 'Owner'),
  cashier('cashier', 'Cashier');

  const AuditActor(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static AuditActor fromDbValue(String value) {
    return values.firstWhere((actor) => actor.dbValue == value);
  }
}

/// What happened. Same idea as PaymentMethod: [dbValue] is what is saved,
/// written out so renaming a choice in code never breaks saved entries.
enum AuditAction {
  // Sales
  saleVoided('sale_voided', 'Sale voided'),
  saleRefunded('sale_refunded', 'Sale refunded'),

  // Menu items
  itemAdded('item_added', 'Item added'),
  itemEdited('item_edited', 'Item edited'),
  itemDeleted('item_deleted', 'Item deleted'),
  priceChanged('price_changed', 'Price changed'),
  itemSoldOut('item_sold_out', 'Marked sold out'),
  itemAvailable('item_available', 'Marked available'),
  itemsReordered('items_reordered', 'Items reordered'),

  // Categories
  categoryAdded('category_added', 'Category added'),
  categoryRenamed('category_renamed', 'Category renamed'),
  categoryDeleted('category_deleted', 'Category deleted'),
  categoriesReordered('categories_reordered', 'Categories reordered'),
  categoryMovedToAddOns('category_moved_to_add_ons', 'Moved to add-ons'),

  // Add-ons
  addOnAdded('add_on_added', 'Add-on added'),
  addOnEdited('add_on_edited', 'Add-on edited'),
  addOnDeleted('add_on_deleted', 'Add-on deleted'),
  addOnsReordered('add_ons_reordered', 'Add-ons reordered'),

  // Owner PIN
  ownerPinSet('owner_pin_set', 'Owner PIN created'),
  ownerUnlocked('owner_unlocked', 'Owner mode unlocked'),
  pinFailed('pin_failed', 'Wrong PIN'),
  ownerPinChanged('owner_pin_changed', 'Owner PIN changed'),
  recoveryCodeCreated('recovery_code_created', 'Recovery code created'),
  ownerPinRecovered('owner_pin_recovered', 'Owner PIN reset with code'),

  // Staff
  signedIn('signed_in', 'Signed in'),
  locked('locked', 'Locked'),
  staffAdded('staff_added', 'Cashier added'),
  staffRenamed('staff_renamed', 'Staff renamed'),
  staffDeactivated('staff_deactivated', 'Cashier deactivated'),
  staffReactivated('staff_reactivated', 'Cashier reactivated'),
  staffPinReset('staff_pin_reset', 'Cashier PIN reset'),

  // Backup
  backupMade('backup_made', 'Backup made'),
  backupRestored('backup_restored', 'Backup restored'),

  // Settings (store info, receipt, ...). PINs are never written here.
  settingsChanged('settings_changed', 'Settings changed');

  const AuditAction(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static AuditAction fromDbValue(String value) {
    return values.firstWhere((action) => action.dbValue == value);
  }
}

/// One line of the activity log: who did what, and when.
///
/// Entries are only ever added, never changed or deleted, so the log can be
/// trusted when checking what happened at the counter.
class AuditEntry {
  /// `null` until saved; SQLite numbers the entries 1, 2, 3, ...
  final int? id;
  final DateTime createdAt;
  final AuditActor actor;
  final AuditAction action;

  /// A short, readable description, e.g. "Café Latte: Regular ₱140.00 →
  /// ₱150.00". Empty when the action says it all.
  final String details;

  /// The id of the thing it is about (a sale number, a menu item id...),
  /// or null. Kept as text because menu ids are text and sale ids numbers.
  final String? relatedId;

  /// The staff member signed in when it happened, or null for entries
  /// written before staff profiles existed (and on the lock screen, before
  /// anyone signed in).
  final String? cashierId;

  /// That staff member's name, filled in when entries are read (it isn't
  /// saved in this table). Null when [cashierId] is.
  final String? cashierName;

  const AuditEntry({
    this.id,
    required this.createdAt,
    required this.actor,
    required this.action,
    this.details = '',
    this.relatedId,
    this.cashierId,
    this.cashierName,
  });

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'created_at': createdAt.millisecondsSinceEpoch,
      'actor': actor.dbValue,
      'action': action.dbValue,
      'details': details,
      'related_id': relatedId,
      'cashier_id': cashierId,
    };
  }

  /// [row] may include `cashier_name` (joined from the staff table).
  factory AuditEntry.fromMap(Map<String, Object?> row) {
    return AuditEntry(
      id: row['id'] as int,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
      actor: AuditActor.fromDbValue(row['actor'] as String),
      action: AuditAction.fromDbValue(row['action'] as String),
      details: row['details'] as String,
      relatedId: row['related_id'] as String?,
      cashierId: row['cashier_id'] as String?,
      cashierName: row['cashier_name'] as String?,
    );
  }
}
