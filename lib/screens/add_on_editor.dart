import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/add_on.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/utils/currency.dart';
import 'package:pos_flutter/utils/peso_input_formatter.dart';
import 'package:pos_flutter/widgets/add_on_row.dart';
import 'package:pos_flutter/widgets/app_text_field.dart';
import 'package:pos_flutter/widgets/edit_panel.dart';
import 'package:pos_flutter/widgets/section_card.dart';

/// The "Edit add-on" panel on the right of Menu management, shown when the
/// Add-ons list is open. Also used for a new add-on.
///
/// ```
///  Edit add-on                  [×]
///  Name          [Oat milk        ]
///  Price         [₱35.00          ]
///  Offered on 8 items
///  [Delete]        [Save changes]
/// ```
///
/// Which items offer an add-on is chosen in each item's panel, so this
/// panel only shows how many do.
class AddOnEditor extends StatefulWidget {
  /// The add-on being edited, or null for a new one.
  final AddOn? addOn;

  /// The names of all the other add-ons, to refuse a duplicate.
  final List<String> otherNames;

  /// How many items offer this add-on (0 for a new one).
  final int itemCount;

  /// Saves the add-on. The panel shows "Saving…" until it finishes.
  final Future<void> Function(AddOn addOn) onSave;

  /// Asks to delete the add-on. Null for a new one.
  final VoidCallback? onDelete;

  final VoidCallback onClose;

  /// Called on every change, so the screen can ask "Discard changes?".
  final VoidCallback onEdited;

  const AddOnEditor({
    super.key,
    required this.addOn,
    required this.otherNames,
    required this.itemCount,
    required this.onSave,
    required this.onDelete,
    required this.onClose,
    required this.onEdited,
  });

  @override
  State<AddOnEditor> createState() => _AddOnEditorState();
}

class _AddOnEditorState extends State<AddOnEditor> {
  late final TextEditingController _name;
  late final TextEditingController _price;
  String? _nameError;
  String? _priceError;
  bool _showErrors = false;
  bool _isSaving = false;

  bool get _isNew => widget.addOn == null;

  @override
  void initState() {
    super.initState();
    final addOn = widget.addOn;
    _name = TextEditingController(text: addOn?.name ?? '');
    _price = TextEditingController(
      text: addOn == null ? '' : centavosToInput(addOn.price),
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    super.dispose();
  }

  void _changed() {
    widget.onEdited();
    if (_showErrors) setState(_validate);
  }

  /// Sets the error messages; true if all is well. Call inside setState.
  bool _validate() {
    final name = _name.text.trim();
    final taken = widget.otherNames.any(
      (other) => other.toLowerCase() == name.toLowerCase(),
    );
    _nameError = name.isEmpty
        ? 'Enter the add-on name.'
        : (taken ? 'There is already an add-on called "$name".' : null);
    // ₱0 is fine here: a free choice like "Warmed" or "Less ice".
    _priceError = parsePesoInput(_price.text) == null
        ? 'Enter a price (0 if free).'
        : null;
    return _nameError == null && _priceError == null;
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
      await widget.onSave(
        AddOn(
          id: widget.addOn?.id ?? '',
          name: _name.text.trim(),
          price: parsePesoInput(_price.text)!,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return EditPanel(
      title: _isNew ? 'New add-on' : 'Edit add-on',
      onClose: widget.onClose,
      saveLabel: _isNew ? 'Add add-on' : 'Save changes',
      onSave: _save,
      isSaving: _isSaving,
      onDelete: widget.onDelete,
      children: [
        AppTextField(
          label: 'Name',
          controller: _name,
          hintText: 'e.g. Oat milk',
          errorText: _nameError,
          autofocus: _isNew,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.next,
          onChanged: (_) => _changed(),
        ),
        const SizedBox(height: AppSpacing.s24),
        AppTextField(
          label: 'Price',
          controller: _price,
          hintText: '0.00',
          prefixText: '₱',
          errorText: _priceError,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [pesoInputFormatter],
          onChanged: (_) => _changed(),
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          'Added to the item\'s price. Use 0 for a free choice, like '
          '"Warmed".',
          style: AppTextStyles.caption.copyWith(color: AppColors.muted),
        ),
        const SizedBox(height: AppSpacing.s24),
        SectionCard(
          child: Row(
            children: [
              const Icon(Icons.info_outline, color: AppColors.muted),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Text(
                  '${offeredOnText(widget.itemCount)}. To change which items '
                  'offer it, open an item and tick it under "Add-ons '
                  'customers can pick".',
                  style: AppTextStyles.body,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
