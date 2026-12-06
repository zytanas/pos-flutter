import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/add_on.dart';
import 'package:pos_flutter/models/menu_item.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/utils/currency.dart';
import 'package:pos_flutter/widgets/app_button.dart';
import 'package:pos_flutter/widgets/option_chip.dart';

/// What the cashier picked in the dialog: one size and any add-ons.
///
/// Dart note: this is a *record type* with named fields, a lightweight
/// way to return two values together without writing a class (a bit like
/// returning `{ size, addOns }` from a JS function). You read them as
/// `choice.size` and `choice.addOns`. `typedef` just gives the type a name.
typedef ItemChoice = ({MenuSize size, List<AddOn> addOns});

/// Opens the size/add-on picker for [item]. Returns the choice, or null if
/// the cashier cancels.
///
/// [addOns] are the add-ons this item allows (from `Menu.addOnsFor`).
/// Pass [initial] to edit a line already in the cart: its choices start
/// selected and the button says "Update".
Future<ItemChoice?> showItemOptionsDialog({
  required BuildContext context,
  required MenuItem item,
  required List<AddOn> addOns,
  ItemChoice? initial,
}) {
  return showDialog<ItemChoice>(
    context: context,
    builder: (dialogContext) =>
        ItemOptionsDialog(item: item, addOns: addOns, initial: initial),
  );
}

/// The picker itself:
///
/// ```
///   Café Latte
///   Size
///   (✓ Regular ₱140) ( Large ₱160 )
///   Add-ons
///   (✓ Oat milk +₱35) ( Extra shot +₱40 ) ( Vanilla syrup +₱25 )
///   [ Cancel ]  [ Add to order · ₱175.00 ]
/// ```
class ItemOptionsDialog extends StatefulWidget {
  final MenuItem item;
  final List<AddOn> addOns;
  final ItemChoice? initial;

  const ItemOptionsDialog({
    super.key,
    required this.item,
    required this.addOns,
    this.initial,
  });

  @override
  State<ItemOptionsDialog> createState() => _ItemOptionsDialogState();
}

class _ItemOptionsDialogState extends State<ItemOptionsDialog> {
  /// Dart note: `late` lets a field be set from `widget` (which isn't
  /// available yet when fields are first created). It's filled in right
  /// before the first build.
  late MenuSize _size = widget.initial?.size ?? widget.item.defaultSize;

  /// Ids of the picked add-ons. A Set, because each can be picked once.
  late final Set<String> _addOnIds = {
    for (final addOn in widget.initial?.addOns ?? const <AddOn>[]) addOn.id,
  };

  bool get _isEditing => widget.initial != null;

  /// Picked add-ons in the menu's order (not the order they were tapped).
  List<AddOn> get _pickedAddOns =>
      widget.addOns.where((addOn) => _addOnIds.contains(addOn.id)).toList();

  int get _unitPrice =>
      _pickedAddOns.fold(_size.price, (sum, addOn) => sum + addOn.price);

  void _toggleAddOn(AddOn addOn) {
    setState(() {
      // Dart note: `Set.remove` returns false if it wasn't there, so this
      // removes it if picked, otherwise adds it.
      if (!_addOnIds.remove(addOn.id)) {
        _addOnIds.add(addOn.id);
      }
    });
  }

  void _confirm() {
    Navigator.of(context).pop<ItemChoice>((size: _size, addOns: _pickedAddOns));
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;

    return Dialog(
      insetPadding: const EdgeInsets.all(AppSpacing.s24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: AppSizes.optionsDialogWidth,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(item.name, style: AppTextStyles.title),
              const SizedBox(height: AppSpacing.s16),
              // Flexible + scroll: a long add-on list scrolls instead of
              // pushing the buttons off the screen.
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (item.sizes.length > 1) ...[
                        const Text('Size', style: AppTextStyles.label),
                        const SizedBox(height: AppSpacing.s8),
                        _chips([
                          for (final size in item.sizes)
                            OptionChip(
                              label:
                                  '${size.name} '
                                  '${formatPesoCompact(size.price)}',
                              isSelected: size.name == _size.name,
                              onTap: () => setState(() => _size = size),
                            ),
                        ]),
                        const SizedBox(height: AppSpacing.s24),
                      ],
                      if (widget.addOns.isNotEmpty) ...[
                        const Text('Add-ons', style: AppTextStyles.label),
                        const SizedBox(height: AppSpacing.s8),
                        _chips([
                          for (final addOn in widget.addOns)
                            OptionChip(
                              // Free add-ons ("Warmed") show no price.
                              label: addOn.price == 0
                                  ? addOn.name
                                  : '${addOn.name} '
                                        '+${formatPesoCompact(addOn.price)}',
                              isSelected: _addOnIds.contains(addOn.id),
                              onTap: () => _toggleAddOn(addOn),
                            ),
                        ]),
                        const SizedBox(height: AppSpacing.s24),
                      ],
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Cancel',
                      variant: AppButtonVariant.secondary,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s12),
                  Expanded(
                    flex: 2,
                    child: AppButton(
                      label:
                          '${_isEditing ? 'Update' : 'Add to order'} · '
                          '${formatPeso(_unitPrice)}',
                      onPressed: _confirm,
                    ),
                  ),
                ],
              ),
              // The button shows the price of ONE; say so when editing a
              // line that may hold several.
              if (_isEditing) ...[
                const SizedBox(height: AppSpacing.s8),
                Text(
                  'Price of one. The quantity stays the same.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.caption.copyWith(color: AppColors.muted),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Chips that wrap onto the next line when they don't fit, with even gaps.
  Widget _chips(List<Widget> chips) {
    return Wrap(
      spacing: AppSpacing.s8,
      runSpacing: AppSpacing.s8,
      children: chips,
    );
  }
}
