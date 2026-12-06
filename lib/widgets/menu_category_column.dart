import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/menu_category.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/widgets/app_button.dart';
import 'package:pos_flutter/widgets/category_list_tile.dart';

/// The left column of Menu management (Menu management.png):
///
/// ```
///  Categories
///   All items      12
///  [Coffee          6]   ← hold and drag to reorder categories
///   Non-Coffee      3
///   Pastries        3
///  ─────────────────
///   Add-ons         4
///  [+ Add category  ]
/// ```
///
/// It only shows the choices; the Menu management screen decides what
/// happens when one is tapped or dragged.
class MenuCategoryColumn extends StatelessWidget {
  final List<MenuCategory> categories;

  /// How many items each category has, by category id.
  final Map<String, int> itemCounts;
  final int totalItemCount;
  final int addOnCount;

  /// The selected category, or null for "All items" (or for Add-ons when
  /// [addOnsSelected]).
  final String? selectedCategoryId;
  final bool addOnsSelected;

  final VoidCallback onAllItems;
  final ValueChanged<String> onCategory;
  final VoidCallback onAddOns;
  final VoidCallback onAddCategory;

  /// A category was dragged from [oldIndex] to [newIndex] (positions in
  /// [categories]).
  final void Function(int oldIndex, int newIndex) onReorder;

  const MenuCategoryColumn({
    super.key,
    required this.categories,
    required this.itemCounts,
    required this.totalItemCount,
    required this.addOnCount,
    required this.selectedCategoryId,
    required this.addOnsSelected,
    required this.onAllItems,
    required this.onCategory,
    required this.onAddOns,
    required this.onAddCategory,
    required this.onReorder,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppSizes.categoryColumnWidth,
      decoration: const BoxDecoration(
        color: AppColors.panel,
        border: Border(
          right: BorderSide(
            color: AppColors.border,
            width: AppSizes.borderWidth,
          ),
        ),
      ),
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.s12),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.s8,
              AppSpacing.s12,
              AppSpacing.s8,
              AppSpacing.s16,
            ),
            child: Text(
              'Categories',
              style: AppTextStyles.label.copyWith(color: AppColors.text2),
            ),
          ),
          CategoryListTile(
            label: 'All items',
            count: totalItemCount,
            isSelected: !addOnsSelected && selectedCategoryId == null,
            onTap: onAllItems,
          ),
          _buildCategoryList(),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.s8),
            child: Divider(height: 1, color: AppColors.border),
          ),
          CategoryListTile(
            label: 'Add-ons',
            count: addOnCount,
            isSelected: addOnsSelected,
            onTap: onAddOns,
          ),
          const SizedBox(height: AppSpacing.s16),
          AppButton(
            label: 'Add category',
            icon: Icons.add,
            variant: AppButtonVariant.secondary,
            // Small: less side padding, so the label fits the column.
            size: AppButtonSize.small,
            onPressed: onAddCategory,
          ),
          if (categories.length > 1) ...[
            const SizedBox(height: AppSpacing.s12),
            Text(
              'Hold a category and drag it to change the order of the tabs.',
              textAlign: TextAlign.center,
              style: AppTextStyles.caption.copyWith(color: AppColors.muted),
            ),
          ],
        ],
      ),
    );
  }

  /// The categories, which can be reordered by holding one and dragging.
  ///
  /// Flutter note: this list sits inside the column's scrolling ListView,
  /// so it must not scroll itself: `shrinkWrap` makes it only as tall as
  /// its rows, and NeverScrollableScrollPhysics turns off its own
  /// scrolling. ReorderableDelayedDragStartListener starts a drag after a
  /// long press, so a normal tap still selects the category.
  Widget _buildCategoryList() {
    return ReorderableListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      itemCount: categories.length,
      onReorderItem: onReorder,
      itemBuilder: (context, index) {
        final category = categories[index];
        return ReorderableDelayedDragStartListener(
          key: ValueKey(category.id),
          index: index,
          child: Padding(
            padding: const EdgeInsets.only(top: AppSpacing.s4),
            child: CategoryListTile(
              label: category.name,
              count: itemCounts[category.id] ?? 0,
              isSelected: !addOnsSelected && selectedCategoryId == category.id,
              onTap: () => onCategory(category.id),
            ),
          ),
        );
      },
    );
  }
}
