import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/menu_category.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/widgets/category_tab.dart';

/// A horizontal row of category pill tabs, each with an item count:
/// "All 12 · Coffee 6 · Non-Coffee 3 · Pastries 3".
///
/// This widget holds no state of its own. The parent tells it which category
/// is selected and gets told when the cashier taps another one, like a Vue
/// component with a prop plus an emitted event (`v-model` style).
class CategoryTabs extends StatelessWidget {
  /// The categories, in tab order. "All" is added in front automatically.
  final List<MenuCategory> categories;

  /// How many items each category has, by category id, e.g.
  /// {'coffee': 6}.
  ///
  /// Dart note: `Map<String, int>` is like a JS object (or `Map`) whose keys
  /// are Strings and values are ints.
  final Map<String, int> counts;

  /// The count on the "All" tab.
  final int totalCount;

  /// The selected category's id, or null when "All" is selected.
  final String? selectedCategoryId;

  /// Dart note: `ValueChanged<String?>` is a function type: a function that
  /// takes a String-or-null and returns nothing. It is the "emit" of this
  /// widget. It's called with null when "All" is tapped.
  final ValueChanged<String?> onSelected;

  const CategoryTabs({
    super.key,
    required this.categories,
    required this.counts,
    required this.totalCount,
    required this.selectedCategoryId,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppSizes.buttonSmall,
      // Scrolls sideways if the owner adds more categories than fit.
      // Dart note: `[...]` with a `for` inside builds the list in place,
      // like `[allTab, ...categories.map(...)]` in JS.
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          CategoryTab(
            label: 'All',
            count: totalCount,
            isActive: selectedCategoryId == null,
            onTap: () => onSelected(null),
          ),
          for (final category in categories) ...[
            const SizedBox(width: AppSpacing.s8),
            CategoryTab(
              label: category.name,
              count: counts[category.id] ?? 0,
              isActive: category.id == selectedCategoryId,
              onTap: () => onSelected(category.id),
            ),
          ],
        ],
      ),
    );
  }
}
