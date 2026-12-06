import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/menu_category.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/widgets/app_button.dart';
import 'package:pos_flutter/widgets/app_text_field.dart';

/// What the owner chose in the category dialog.
///
/// Dart note: a `sealed` class is a closed family of types: only the
/// classes in this file can extend it. A `switch` over one must handle
/// every member (here CategorySaved and CategoryDeleted), and Dart reports
/// an error if a case is missing. It's like a TypeScript union type
/// `{type: 'saved', name} | {type: 'deleted'}`.
sealed class CategoryDialogResult {
  const CategoryDialogResult();
}

/// Save (new or renamed) with this name.
final class CategorySaved extends CategoryDialogResult {
  final String name;
  const CategorySaved(this.name);
}

/// Delete the category (only offered when it has no items).
final class CategoryDeleted extends CategoryDialogResult {
  const CategoryDeleted();
}

/// Opens the dialog to add a category ([category] null) or to rename or
/// delete one. Returns null if cancelled.
///
/// [otherNames] are the other categories' names, to refuse a duplicate.
/// [itemCount] is how many items [category] has: a category can only be
/// deleted when it's empty.
Future<CategoryDialogResult?> showCategoryDialog({
  required BuildContext context,
  MenuCategory? category,
  required List<String> otherNames,
  int itemCount = 0,
}) {
  return showDialog<CategoryDialogResult>(
    context: context,
    builder: (_) => CategoryDialog(
      category: category,
      otherNames: otherNames,
      itemCount: itemCount,
    ),
  );
}

class CategoryDialog extends StatefulWidget {
  final MenuCategory? category;
  final List<String> otherNames;
  final int itemCount;

  const CategoryDialog({
    super.key,
    required this.category,
    required this.otherNames,
    required this.itemCount,
  });

  @override
  State<CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<CategoryDialog> {
  late final TextEditingController _name = TextEditingController(
    text: widget.category?.name ?? '',
  );
  String? _error;

  bool get _isNew => widget.category == null;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    final taken = widget.otherNames.any(
      (other) => other.toLowerCase() == name.toLowerCase(),
    );
    if (name.isEmpty) {
      setState(() => _error = 'Enter a category name.');
    } else if (taken) {
      setState(() => _error = 'There is already a category called "$name".');
    } else {
      Navigator.of(context).pop(CategorySaved(name));
    }
  }

  @override
  Widget build(BuildContext context) {
    final itemCount = widget.itemCount;
    return AlertDialog(
      title: Text(_isNew ? 'New category' : 'Edit category'),
      content: SizedBox(
        width: AppSizes.categoryDialogWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTextField(
              label: 'Category name',
              controller: _name,
              hintText: 'e.g. Milk Tea',
              errorText: _error,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _save(),
            ),
            if (!_isNew && itemCount > 0) ...[
              const SizedBox(height: AppSpacing.s12),
              Text(
                'To delete this category, first move its '
                '${itemCount == 1 ? 'item' : '$itemCount items'} to another '
                'category or delete ${itemCount == 1 ? 'it' : 'them'}.',
                style: AppTextStyles.caption.copyWith(color: AppColors.muted),
              ),
            ],
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.all(AppSpacing.s24),
      actions: [
        Row(
          children: [
            if (!_isNew)
              AppButton(
                label: 'Delete',
                variant: AppButtonVariant.danger,
                onPressed: itemCount > 0
                    ? null
                    : () => Navigator.of(context).pop(const CategoryDeleted()),
              ),
            const Spacer(),
            AppButton(
              label: 'Cancel',
              variant: AppButtonVariant.secondary,
              onPressed: () => Navigator.of(context).pop(),
            ),
            const SizedBox(width: AppSpacing.s12),
            AppButton(
              label: _isNew ? 'Add category' : 'Save',
              onPressed: _save,
            ),
          ],
        ),
      ],
    );
  }
}
