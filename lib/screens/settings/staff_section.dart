import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/staff_member.dart';
import 'package:pos_flutter/services/staff_service.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/widgets/app_button.dart';
import 'package:pos_flutter/widgets/app_switch.dart';
import 'package:pos_flutter/widgets/recovery_code_view.dart';
import 'package:pos_flutter/widgets/section_card.dart';
import 'package:pos_flutter/widgets/settings_page.dart';
import 'package:pos_flutter/widgets/staff_avatar.dart';
import 'package:pos_flutter/widgets/staff_dialogs.dart';

/// Settings → Staff & PINs: the owner and the cashiers.
///
/// ```
/// ┌───────────────────────────────────────────────────────────┐
/// │ (M) Maria   Owner              [Rename] [Change PIN]       │
/// │ (A) Ana     Cashier            [Rename] [Reset PIN]  [●  ] │
/// │ (B) Ben     Cashier · Inactive [Rename] [Reset PIN]  [  ○] │
/// └───────────────────────────────────────────────────────────┘
/// [+ Add cashier]
/// ```
///
/// Every change is saved straight away (each one goes through its own
/// dialog), so this section has no Save bar. The switch turns a cashier's
/// profile on or off: inactive cashiers can't sign in, but their old sales
/// still show their name.
class StaffSection extends StatefulWidget {
  final StaffService staffService;

  const StaffSection({super.key, required this.staffService});

  @override
  State<StaffSection> createState() => _StaffSectionState();
}

class _StaffSectionState extends State<StaffSection> {
  List<StaffMember>? _staff;
  bool _hasRecoveryCode = true;
  bool _loadFailed = false;

  StaffService get _service => widget.staffService;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final staff = await _service.allStaff();
      final hasCode = await _service.hasRecoveryCode();
      if (!mounted) return;
      setState(() {
        _staff = staff;
        _hasRecoveryCode = hasCode;
        _loadFailed = false;
      });
    } catch (error, stackTrace) {
      debugPrint('Staff: $error\n$stackTrace');
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  /// Runs [action], reloads the list, and shows [failure] if it threw.
  Future<void> _run(Future<void> Function() action, String failure) async {
    try {
      await action();
    } catch (error, stackTrace) {
      debugPrint('Staff: $error\n$stackTrace');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure)));
      }
    }
    await _load();
  }

  Future<void> _addCashier() async {
    final name = await showStaffNameDialog(
      context: context,
      title: 'Add cashier',
      submitLabel: 'Next',
      validate: (name) => _service.nameError(name),
    );
    if (name == null || !mounted) return;
    await showNewPinDialog(
      context: context,
      heading: 'Choose a PIN for $name',
      explanation: '4 to 6 digits. $name types it to sign in.',
      save: (pin) async {
        await _service.addCashier(name: name, pin: pin);
        return null;
      },
    );
    await _load();
  }

  Future<void> _rename(StaffMember member) async {
    final name = await showStaffNameDialog(
      context: context,
      title: 'Rename ${member.name}',
      submitLabel: 'Save',
      initialName: member.name,
      validate: (name) => _service.nameError(name, except: member),
    );
    if (name == null) return;
    await _run(
      () => _service.rename(member, name),
      'Could not rename. Try again.',
    );
  }

  Future<void> _changePin(StaffMember member) async {
    if (member.isOwner) {
      await showNewPinDialog(
        context: context,
        heading: 'Choose a new owner PIN',
        explanation:
            '4 to 6 digits. You also get a new recovery code; the old one '
            'stops working.',
        save: (pin) => _service.changeOwnerPin(pin),
      );
    } else {
      await showNewPinDialog(
        context: context,
        heading: 'New PIN for ${member.name}',
        explanation: '4 to 6 digits. Their old PIN stops working.',
        save: (pin) async {
          await _service.resetCashierPin(member, pin);
          return null;
        },
      );
    }
    await _load();
  }

  Future<void> _setActive(StaffMember member, bool isActive) async {
    await _run(
      () => _service.setActive(member, isActive),
      'Could not change ${member.name}. Try again.',
    );
  }

  Future<void> _createRecoveryCode() async {
    try {
      final code = await _service.createRecoveryCode();
      if (mounted) await showRecoveryCodeDialog(context, code);
    } catch (error, stackTrace) {
      debugPrint('Recovery code: $error\n$stackTrace');
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final staff = _staff;
    return SettingsPage(
      title: 'Staff & PINs',
      subtitle:
          'Everyone signs in with their own PIN. Sales, voids and the '
          'activity log show who did what.',
      children: [
        if (_loadFailed)
          Text(
            'Could not load the staff list.',
            style: AppTextStyles.body.copyWith(color: AppColors.danger),
          )
        else if (staff == null)
          const Center(child: CircularProgressIndicator())
        else ...[
          if (!_hasRecoveryCode) ...[
            _RecoveryBanner(onCreate: _createRecoveryCode),
            const SizedBox(height: AppSpacing.s16),
          ],
          SectionCard(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s16,
              vertical: AppSpacing.s8,
            ),
            child: Column(
              children: [
                for (final (index, member) in staff.indexed) ...[
                  if (index > 0) const Divider(height: 1),
                  _StaffRow(
                    member: member,
                    onRename: () => _rename(member),
                    onChangePin: () => _changePin(member),
                    onActiveChanged: member.isOwner
                        ? null
                        : (value) => _setActive(member, value),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          Align(
            alignment: Alignment.centerLeft,
            child: AppButton(
              label: 'Add cashier',
              icon: Icons.add,
              onPressed: _addCashier,
            ),
          ),
          const SizedBox(height: AppSpacing.s24),
          Text(
            'Forgot the owner PIN? Tap "Forgot PIN?" on the lock screen and '
            'type the recovery code.',
            style: AppTextStyles.body.copyWith(color: AppColors.muted),
          ),
        ],
      ],
    );
  }
}

class _StaffRow extends StatelessWidget {
  final StaffMember member;
  final VoidCallback onRename;
  final VoidCallback onChangePin;

  /// Null for the owner, who is always active (no switch).
  final ValueChanged<bool>? onActiveChanged;

  const _StaffRow({
    required this.member,
    required this.onRename,
    required this.onChangePin,
    required this.onActiveChanged,
  });

  @override
  Widget build(BuildContext context) {
    final onActiveChanged = this.onActiveChanged;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSizes.lockStaffRowHeight),
      child: Row(
        children: [
          StaffAvatar(name: member.name, isOwner: member.isOwner),
          const SizedBox(width: AppSpacing.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  member.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.item.copyWith(
                    color: member.isActive ? AppColors.ink : AppColors.muted,
                  ),
                ),
                Text(staffRoleLabel(member), style: AppTextStyles.caption),
              ],
            ),
          ),
          AppButton(
            label: 'Rename',
            variant: AppButtonVariant.secondary,
            size: AppButtonSize.small,
            onPressed: onRename,
          ),
          const SizedBox(width: AppSpacing.s8),
          AppButton(
            label: member.isOwner ? 'Change PIN' : 'Reset PIN',
            variant: AppButtonVariant.secondary,
            size: AppButtonSize.small,
            onPressed: onChangePin,
          ),
          const SizedBox(width: AppSpacing.s12),
          // The same width with or without the switch, so the buttons
          // line up.
          SizedBox(
            width: AppSizes.switchWidth,
            child: onActiveChanged == null
                ? null
                : AppSwitch(
                    value: member.isActive,
                    activeColor: AppColors.success,
                    semanticLabel: '${member.name} active',
                    onChanged: onActiveChanged,
                  ),
          ),
        ],
      ),
    );
  }
}

/// Shown when the owner has no recovery code yet (owner PINs set before
/// this version of the app).
class _RecoveryBanner extends StatelessWidget {
  final VoidCallback onCreate;

  const _RecoveryBanner({required this.onCreate});

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      color: AppColors.accentSoft,
      child: Row(
        children: [
          const Icon(Icons.key_outlined, color: AppColors.accentInk),
          const SizedBox(width: AppSpacing.s12),
          Expanded(
            child: Text(
              'No recovery code yet. Make one so a forgotten owner PIN '
              "doesn't lock you out.",
              style: AppTextStyles.body.copyWith(color: AppColors.accentInk),
            ),
          ),
          const SizedBox(width: AppSpacing.s12),
          AppButton(label: 'Create recovery code', onPressed: onCreate),
        ],
      ),
    );
  }
}
