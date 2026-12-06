import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';

/// A horizontal row of category buttons. The selected one is filled.
///
/// This widget holds no state of its own. The parent tells it which category
/// is selected and gets told when the cashier taps another one, like a Vue
/// component with a prop plus an emitted event (`v-model` style).
class CategoryTabs extends StatelessWidget {
  final List<String> categories;
  final String selectedCategory;

  /// Dart note: `ValueChanged<String>` is a function type: a function that
  /// takes a String and returns nothing. It is the "emit" of this widget.
  final ValueChanged<String> onSelected;

  const CategoryTabs({
    super.key,
    required this.categories,
    required this.selectedCategory,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppSpacing.minTapTarget,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: categories.length,
        separatorBuilder: (context, index) =>
            const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, index) {
          final category = categories[index];
          final isSelected = category == selectedCategory;
          final label = Text(category, style: AppTextStyles.categoryTab);
          const padding = EdgeInsets.symmetric(horizontal: AppSpacing.lg);

          if (isSelected) {
            return FilledButton(
              onPressed: () => onSelected(category),
              style: FilledButton.styleFrom(padding: padding),
              child: label,
            );
          }
          return OutlinedButton(
            onPressed: () => onSelected(category),
            style: OutlinedButton.styleFrom(
              padding: padding,
              backgroundColor: Theme.of(context).colorScheme.surface,
            ),
            child: label,
          );
        },
      ),
    );
  }
}
