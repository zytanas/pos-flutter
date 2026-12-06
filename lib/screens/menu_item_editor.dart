import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/add_on.dart';
import 'package:pos_flutter/models/menu_category.dart';
import 'package:pos_flutter/models/menu_item.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/utils/currency.dart';
import 'package:pos_flutter/widgets/app_button.dart';
import 'package:pos_flutter/widgets/app_icon_button.dart';
import 'package:pos_flutter/widgets/app_switch.dart';
import 'package:pos_flutter/widgets/app_text_field.dart';
import 'package:pos_flutter/widgets/option_chip.dart';
import 'package:pos_flutter/widgets/section_card.dart';

/// The "Edit item" panel on the right of Menu management
/// (Menu management.png), also used for a new item.
///
/// ```
///  Edit item                    [×]
///  Item name     [Café Latte      ]
///  Category      [Coffee         ▾]
///  Sizes and prices
///    [Regular   ] [₱ 140.00] [×]
///    [Large     ] [₱ 160.00] [×]
///    + Add size
///  Add-ons customers can pick
///    (✓ Extra shot +₱40) (Oat milk +₱35) ...
///  [Available today            ●]
///  [Delete]        [Save changes]
/// ```
///
/// The panel only keeps the typed values (a "draft"). Nothing is saved
/// until Save is tapped; then [onSave] gets the finished item and the
/// Menu management screen writes it to the database.
///
/// Exception: "Available today" on an existing item saves straight away,
/// exactly like the switch in the list, so the two can never disagree.
class MenuItemEditor extends StatefulWidget {
  /// The item being edited, or null for a new item.
  final MenuItem? item;

  final List<MenuCategory> categories;

  /// The shop's add-on list, to choose from.
  final List<AddOn> addOns;

  /// The category a new item starts in (ignored when editing).
  final String initialCategoryId;

  /// Saves the item. The panel shows "Saving…" until it finishes.
  final Future<void> Function(MenuItem item) onSave;

  /// Asks to delete the item. Null for a new item (nothing to delete).
  final VoidCallback? onDelete;

  /// Marks an existing item available or sold out (saved at once).
  final ValueChanged<bool>? onAvailableChanged;

  /// The × button.
  final VoidCallback onClose;

  /// Called on every change, so the screen can ask "Discard changes?"
  /// before closing the panel.
  final VoidCallback onEdited;

  const MenuItemEditor({
    super.key,
    required this.item,
    required this.categories,
    required this.addOns,
    required this.initialCategoryId,
    required this.onSave,
    required this.onDelete,
    required this.onAvailableChanged,
    required this.onClose,
    required this.onEdited,
  });

  @override
  State<MenuItemEditor> createState() => _MenuItemEditorState();
}

/// One row under "Sizes and prices": its two text fields and their error
/// messages.
class _SizeDraft {
  final TextEditingController name;
  final TextEditingController price;
  String? nameError;
  String? priceError;

  _SizeDraft({String name = '', String price = ''})
    : name = TextEditingController(text: name),
      price = TextEditingController(text: price);

  void dispose() {
    name.dispose();
    price.dispose();
  }
}

class _MenuItemEditorState extends State<MenuItemEditor> {
  late final TextEditingController _name;
  late String _categoryId;
  late final List<_SizeDraft> _sizes;
  late final Set<String> _addOnIds;

  /// Only used for a new item; an existing item shows its live value.
  bool _newIsAvailable = true;

  String? _nameError;

  /// True after Save was tapped once with mistakes: from then on the error
  /// messages update as the owner types, so they disappear when fixed.
  bool _showErrors = false;
  bool _isSaving = false;

  bool get _isNew => widget.item == null;

  /// Only lets a price field hold something like "140" or "140.50".
  static final TextInputFormatter _priceFormatter =
      TextInputFormatter.withFunction(
        (oldValue, newValue) =>
            pesoInputPattern.hasMatch(newValue.text) ? newValue : oldValue,
      );

  /// Flutter note: `initState` runs once when the panel opens. The screen
  /// gives the panel a new `key` for every item, so opening another item
  /// builds a fresh panel (and runs this again) instead of reusing this one.
  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _name = TextEditingController(text: item?.name ?? '');
    final categoryIds = widget.categories.map((c) => c.id);
    final wanted = item?.categoryId ?? widget.initialCategoryId;
    _categoryId = categoryIds.contains(wanted) ? wanted : categoryIds.first;
    _sizes = item == null
        ? [_SizeDraft()]
        : [
            for (final size in item.sizes)
              _SizeDraft(name: size.name, price: centavosToInput(size.price)),
          ];
    _addOnIds = {...?item?.addOnIds};
  }

  /// Flutter note: text controllers must be disposed (freed) when the panel
  /// closes, like removing listeners in Vue's `beforeUnmount`.
  @override
  void dispose() {
    _name.dispose();
    for (final size in _sizes) {
      size.dispose();
    }
    super.dispose();
  }

  // ---------- Changes ----------

  /// Every field calls this when it changes.
  void _changed() {
    widget.onEdited();
    // Re-check while errors are showing, so fixed ones go away.
    if (_showErrors) setState(_validate);
  }

  void _addSize() {
    setState(() => _sizes.add(_SizeDraft()));
    _changed();
  }

  void _removeSize(_SizeDraft size) {
    setState(() => _sizes.remove(size));
    size.dispose();
    _changed();
  }

  void _toggleAddOn(String addOnId) {
    setState(() {
      // Dart note: Set.remove returns false if it wasn't there, so this
      // removes it if present and adds it otherwise.
      if (!_addOnIds.remove(addOnId)) _addOnIds.add(addOnId);
    });
    _changed();
  }

  // ---------- Checking and saving ----------

  /// Sets the error messages. Returns true if everything is filled in
  /// correctly. Call inside setState.
  bool _validate() {
    _nameError = _name.text.trim().isEmpty ? 'Enter the item name.' : null;
    var isValid = _nameError == null;

    // With one size the name may stay empty ("₱65.00" only). With several,
    // each needs its own name, or the cashier couldn't tell them apart.
    final needsNames = _sizes.length > 1;
    final seenNames = <String>{};
    for (final size in _sizes) {
      final name = size.name.text.trim();
      if (needsNames && name.isEmpty) {
        size.nameError = 'Name this size.';
      } else if (name.isNotEmpty && !seenNames.add(name.toLowerCase())) {
        size.nameError = 'Already used.';
      } else {
        size.nameError = null;
      }

      final price = parsePesoInput(size.price.text);
      size.priceError = switch (price) {
        null => 'Enter a price.',
        0 => 'Must be over ₱0.',
        _ => null,
      };

      if (size.nameError != null || size.priceError != null) {
        isValid = false;
      }
    }
    return isValid;
  }

  /// The item as filled in. Only call after [_validate] returned true.
  MenuItem _buildItem() {
    return MenuItem(
      id: widget.item?.id ?? '',
      name: _name.text.trim(),
      categoryId: _categoryId,
      sizes: [
        for (final size in _sizes)
          MenuSize(
            name: size.name.text.trim(),
            // Dart note: `!` says "this isn't null": _validate checked it.
            price: parsePesoInput(size.price.text)!,
          ),
      ],
      // In the shared list's order, not the order they were tapped.
      addOnIds: [
        for (final addOn in widget.addOns)
          if (_addOnIds.contains(addOn.id)) addOn.id,
      ],
      isAvailable: widget.item?.isAvailable ?? _newIsAvailable,
    );
  }

  Future<void> _save() async {
    var isValid = false;
    setState(() {
      _showErrors = true;
      isValid = _validate();
    });
    if (!isValid) return;

    setState(() => _isSaving = true);
    try {
      await widget.onSave(_buildItem());
    } finally {
      // After a successful save the screen closes the panel, so it may be
      // gone already; `mounted` checks.
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // ---------- Layout ----------

  @override
  Widget build(BuildContext context) {
    // The Android keyboard covers the bottom of the screen (the app doesn't
    // shrink for it), so lift the panel above it: the field being typed in
    // and the Save button stay visible.
    final keyboardHeight = MediaQuery.viewInsetsOf(context).bottom;

    return Container(
      width: AppSizes.editPanelWidth,
      decoration: const BoxDecoration(
        color: AppColors.panel,
        border: Border(
          left: BorderSide(
            color: AppColors.border,
            width: AppSizes.borderWidth,
          ),
        ),
      ),
      padding: EdgeInsets.only(bottom: keyboardHeight),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.s24,
                AppSpacing.s8,
                AppSpacing.s24,
                AppSpacing.s24,
              ),
              children: [
                AppTextField(
                  label: 'Item name',
                  controller: _name,
                  hintText: 'e.g. Café Latte',
                  errorText: _nameError,
                  autofocus: _isNew,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => _changed(),
                ),
                const SizedBox(height: AppSpacing.s24),
                _buildCategoryField(),
                const SizedBox(height: AppSpacing.s24),
                _buildSizes(),
                const SizedBox(height: AppSpacing.s24),
                _buildAddOns(),
                const SizedBox(height: AppSpacing.s24),
                _buildAvailable(),
              ],
            ),
          ),
          _buildActions(),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.s24,
        AppSpacing.s24,
        AppSpacing.s16,
        AppSpacing.s16,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _isNew ? 'New item' : 'Edit item',
              style: AppTextStyles.title,
            ),
          ),
          AppIconButton(
            icon: Icons.close,
            variant: AppIconButtonVariant.outlined,
            semanticLabel: 'Close',
            onPressed: widget.onClose,
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Category', style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.s8),
        // Flutter note: a dropdown that takes its look (white, outlined)
        // from the same inputDecorationTheme as the text fields.
        DropdownButtonFormField<String>(
          initialValue: _categoryId,
          isExpanded: true,
          icon: const Icon(Icons.keyboard_arrow_down),
          borderRadius: AppRadius.input,
          dropdownColor: AppColors.surface,
          style: AppTextStyles.input.copyWith(color: AppColors.ink),
          decoration: const InputDecoration(
            constraints: BoxConstraints(minHeight: AppSizes.input),
          ),
          items: [
            for (final category in widget.categories)
              DropdownMenuItem(value: category.id, child: Text(category.name)),
          ],
          onChanged: (id) {
            if (id == null || id == _categoryId) return;
            setState(() => _categoryId = id);
            _changed();
          },
        ),
      ],
    );
  }

  Widget _buildSizes() {
    final single = _sizes.length == 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Sizes and prices', style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.s8),
        for (final (i, size) in _sizes.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpacing.s8),
          // ObjectKey ties each row to its draft, so removing a middle row
          // doesn't shift the typing focus onto the wrong row.
          Row(
            key: ObjectKey(size),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: AppTextField(
                  controller: size.name,
                  hintText: 'Size name',
                  semanticLabel: 'Size ${i + 1} name',
                  errorText: size.nameError,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => _changed(),
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              Expanded(
                child: AppTextField(
                  controller: size.price,
                  hintText: '0.00',
                  prefixText: '₱',
                  semanticLabel: 'Size ${i + 1} price',
                  errorText: size.priceError,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [_priceFormatter],
                  onChanged: (_) => _changed(),
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              // An item always keeps at least one size.
              AppIconButton(
                icon: Icons.close,
                variant: AppIconButtonVariant.danger,
                semanticLabel: 'Remove size ${i + 1}',
                onPressed: single ? null : () => _removeSize(size),
              ),
            ],
          ),
        ],
        if (single) ...[
          const SizedBox(height: AppSpacing.s8),
          Text(
            'Sold in one size? Leave the size name empty.',
            style: AppTextStyles.caption.copyWith(color: AppColors.muted),
          ),
        ],
        const SizedBox(height: AppSpacing.s8),
        Align(
          alignment: Alignment.centerLeft,
          child: AppButton(
            label: 'Add size',
            icon: Icons.add,
            variant: AppButtonVariant.secondary,
            onPressed: _addSize,
          ),
        ),
      ],
    );
  }

  Widget _buildAddOns() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Add-ons customers can pick', style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.s8),
        if (widget.addOns.isEmpty)
          Text(
            'No add-ons yet.',
            style: AppTextStyles.body.copyWith(color: AppColors.muted),
          )
        else
          // Flutter note: Wrap lays its children in a row and continues on
          // the next line when they don't fit, like CSS `flex-wrap: wrap`.
          Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s8,
            children: [
              for (final addOn in widget.addOns)
                OptionChip(
                  label: addOn.price == 0
                      ? addOn.name
                      : '${addOn.name} +${formatPesoCompact(addOn.price)}',
                  isSelected: _addOnIds.contains(addOn.id),
                  onTap: () => _toggleAddOn(addOn.id),
                ),
            ],
          ),
      ],
    );
  }

  Widget _buildAvailable() {
    final item = widget.item;
    final isAvailable = item?.isAvailable ?? _newIsAvailable;
    return SectionCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Available today', style: AppTextStyles.item),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  'Turn off to mark as sold out',
                  style: AppTextStyles.caption.copyWith(color: AppColors.muted),
                ),
              ],
            ),
          ),
          AppSwitch(
            value: isAvailable,
            activeColor: AppColors.success,
            semanticLabel: 'Available today',
            onChanged: item == null
                ? (value) {
                    setState(() => _newIsAvailable = value);
                    _changed();
                  }
                : widget.onAvailableChanged,
          ),
        ],
      ),
    );
  }

  Widget _buildActions() {
    final onDelete = widget.onDelete;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s24),
      decoration: const BoxDecoration(
        border: Border(
          top: BorderSide(color: AppColors.border, width: AppSizes.borderWidth),
        ),
      ),
      child: Row(
        children: [
          if (onDelete != null) ...[
            AppButton(
              label: 'Delete',
              variant: AppButtonVariant.danger,
              size: AppButtonSize.large,
              onPressed: _isSaving ? null : onDelete,
            ),
            const SizedBox(width: AppSpacing.s12),
          ],
          Expanded(
            child: AppButton(
              label: _isSaving
                  ? 'Saving…'
                  : (_isNew ? 'Add to menu' : 'Save changes'),
              size: AppButtonSize.large,
              onPressed: _isSaving ? null : _save,
            ),
          ),
        ],
      ),
    );
  }
}
