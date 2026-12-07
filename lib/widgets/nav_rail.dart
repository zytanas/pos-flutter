import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/staff_member.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/widgets/staff_avatar.dart';

/// The main sections of the app, in the order they appear in the rail.
///
/// Dart note: an "enhanced enum" (see also StatusChipType): each value
/// carries its label and icon, so the rail can just loop over
/// `AppDestination.values`.
enum AppDestination {
  order('Order', Icons.shopping_bag_outlined),
  history('History', Icons.schedule),
  menu('Menu', Icons.format_list_bulleted),
  reports('Reports', Icons.bar_chart),
  settings('Settings', Icons.tune);

  const AppDestination(this.label, this.icon);

  final String label;
  final IconData icon;

  /// Menu, Reports and Settings need the owner (or the owner PIN).
  bool get isOwnerOnly => this == menu || this == reports || this == settings;
}

/// The white navigation rail on the left of every main screen:
/// app icon at the top, the sections, and Lock at the bottom.
class AppNavRail extends StatelessWidget {
  final AppDestination selected;
  final ValueChanged<AppDestination> onSelected;

  /// Who is signed in, shown above Lock (their initial and first name).
  final StaffMember? signedIn;

  /// Signs out and shows the lock screen.
  final VoidCallback? onLock;

  const AppNavRail({
    super.key,
    required this.selected,
    required this.onSelected,
    this.signedIn,
    this.onLock,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppSizes.navRailWidth,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          right: BorderSide(
            color: AppColors.border,
            width: AppSizes.borderWidth,
          ),
        ),
      ),
      // Normally the rail is taller than its items, and Lock sits at the
      // bottom. If the screen is ever too short, it scrolls instead of
      // overflowing. Flutter note: LayoutBuilder tells us how much height
      // we have; the ConstrainedBox makes the scrolled content at least that
      // tall, and IntrinsicHeight lets the Spacer work inside a scroll view.
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s8,
            vertical: AppSpacing.s16,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              // Never below 0: on Android the very first frame is drawn
              // before the window has a size (height 0), and a negative
              // minimum height is an error.
              minHeight: (constraints.maxHeight - AppSpacing.s16 * 2).clamp(
                0,
                double.infinity,
              ),
            ),
            child: IntrinsicHeight(child: _buildItems()),
          ),
        ),
      ),
    );
  }

  Widget _buildItems() {
    return Column(
      children: [
        const _AppIcon(),
        const SizedBox(height: AppSpacing.s16),
        for (final destination in AppDestination.values) ...[
          _NavItem(
            label: destination.label,
            icon: destination.icon,
            isActive: destination == selected,
            onTap: () => onSelected(destination),
          ),
          const SizedBox(height: AppSpacing.s8),
        ],
        // Spacer takes all the leftover height, pushing Lock to the
        // bottom (like `margin-top: auto` in a CSS flex column).
        const Spacer(),
        if (signedIn case final member?) ...[
          _SignedInBadge(member: member),
          const SizedBox(height: AppSpacing.s8),
        ],
        _NavItem(
          label: 'Lock',
          icon: Icons.lock_outline,
          isActive: false,
          onTap: onLock,
        ),
      ],
    );
  }
}

/// Who is signed in: their initial in a circle, and their name below.
///
/// Dart note: `if (signedIn case final member?)` above checks for null and
/// names the non-null value `member` in one go.
class _SignedInBadge extends StatelessWidget {
  final StaffMember member;

  const _SignedInBadge({required this.member});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Signed in: ${member.name}',
      child: ExcludeSemantics(
        child: Column(
          children: [
            StaffAvatar(name: member.name, isOwner: member.isOwner),
            const SizedBox(height: AppSpacing.s4),
            Text(
              member.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AppTextStyles.navLabel.copyWith(color: AppColors.ink),
            ),
          ],
        ),
      ),
    );
  }
}

/// The amber square with the app's icon, at the top of the rail.
class _AppIcon extends StatelessWidget {
  const _AppIcon();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppSizes.appIcon,
      height: AppSizes.appIcon,
      decoration: BoxDecoration(
        color: AppColors.accent,
        borderRadius: AppRadius.button,
      ),
      child: const Icon(
        Icons.inventory_2_outlined,
        size: AppSizes.iconLarge,
        color: AppColors.ink,
      ),
    );
  }
}

/// One rail item: icon above a small label. Active = ink background with
/// white icon and label; inactive = grey.
class _NavItem extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isActive;
  final VoidCallback? onTap;

  const _NavItem({
    required this.label,
    required this.icon,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = isActive ? AppColors.onInk : AppColors.muted;

    return Semantics(
      button: true,
      selected: isActive,
      child: Material(
        color: isActive ? AppColors.ink : Colors.transparent,
        borderRadius: AppRadius.button,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: double.infinity, // as wide as the rail allows
            height: AppSizes.navItemHeight,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: AppSizes.iconLarge, color: color),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  label,
                  style: AppTextStyles.navLabel.copyWith(color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
