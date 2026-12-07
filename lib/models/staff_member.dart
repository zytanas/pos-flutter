/// What a staff member may do. There is exactly one owner; everyone else
/// is a cashier.
enum StaffRole {
  owner('owner', 'Owner'),
  cashier('cashier', 'Cashier');

  const StaffRole(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static StaffRole fromDbValue(String value) {
    return values.firstWhere((role) => role.dbValue == value);
  }
}

/// One person who uses the till: their name, role and whether they can
/// still sign in. Settings → Staff & PINs manages them.
///
/// The PIN is not part of this class on purpose: only its hash is stored,
/// in the `staff` table, and only StaffService reads it.
///
/// Staff are never deleted (old sales point to them). A cashier who leaves
/// is made inactive: they disappear from the lock screen, but their name
/// stays on the sales they made.
class StaffMember {
  /// Longest name accepted. Names show on the lock screen and receipts.
  static const int maxNameLength = 30;

  /// A random id like "staff-3f9c0a7b12de4e5f" (see DatabaseService).
  final String id;
  final String name;
  final StaffRole role;
  final bool isActive;

  const StaffMember({
    required this.id,
    required this.name,
    required this.role,
    this.isActive = true,
  });

  bool get isOwner => role == StaffRole.owner;

  StaffMember copyWith({String? name, bool? isActive}) {
    return StaffMember(
      id: id,
      name: name ?? this.name,
      role: role,
      isActive: isActive ?? this.isActive,
    );
  }

  factory StaffMember.fromMap(Map<String, Object?> row) {
    return StaffMember(
      id: row['id'] as String,
      name: row['name'] as String,
      role: StaffRole.fromDbValue(row['role'] as String),
      isActive: (row['is_active'] as int) == 1,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is StaffMember &&
        other.id == id &&
        other.name == name &&
        other.role == role &&
        other.isActive == isActive;
  }

  @override
  int get hashCode => Object.hash(id, name, role, isActive);

  @override
  String toString() => 'StaffMember($id, $name, ${role.dbValue})';
}
