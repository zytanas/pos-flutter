import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/widgets/category_tab.dart';

/// A horizontal row of category pill tabs, each with an item count:
/// "All 12 · Coffee 6 · Non-Coffee 3 · Pastries 3".
///
/// This widget holds no state of its own. The parent tells it which category
/// is selected and gets told when the cashier taps another one, like a Vue
/// component with a prop plus an emitted event (`v-model` style).
class CategoryTabs extends StatelessWidget {
  final List<String> categories;

  /// How many items each category has, e.g. {'All': 12, 'Coffee': 6}.
  ///
  /// Dart note: `Map<String, int>` is like a JS object (or `Map`) whose keys
  /// are Strings and values are ints.
  final Map<String, int> counts;

  final String selectedCategory;

  /// Dart note: `ValueChanged<String>` is a function type: a function that
  /// takes a String and returns nothing. It is the "emit" of this widget.
  final ValueChanged<String> onSelected;

  const CategoryTabs({
    super.key,
    required this.categories,
    required this.counts,
    required this.selectedCategory,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppSizes.buttonSmall,
      // Scrolls sideways if the owner adds more categories than fit.
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: categories.length,
        separatorBuilder: (context, index) =>
            const SizedBox(width: AppSpacing.s8),
        itemBuilder: (context, index) {
          final category = categories[index];
          return CategoryTab(
            label: category,
            count: counts[category] ?? 0,
            isActive: category == selectedCategory,
            onTap: () => onSelected(category),
          );
        },
      ),
    );
  }
}
