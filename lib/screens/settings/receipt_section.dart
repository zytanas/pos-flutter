import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/app_settings.dart';
import 'package:pos_flutter/models/payment.dart';
import 'package:pos_flutter/models/sale.dart';
import 'package:pos_flutter/services/receipt_formatter.dart';
import 'package:pos_flutter/services/settings_service.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/widgets/app_text_field.dart';
import 'package:pos_flutter/widgets/receipt_preview_panel.dart';
import 'package:pos_flutter/widgets/section_card.dart';
import 'package:pos_flutter/widgets/segmented_control.dart';
import 'package:pos_flutter/widgets/settings_page.dart';

/// Settings → Receipt: footer message, which store details to print, and
/// the paper width, with a live preview on the right.
///
/// ```
/// Receipt                     [Owner mode] | Receipt preview · 58mm
/// ┌──────────────────────────────────────┐ |   ┌────────────────┐
/// │ Footer message [Thank you!         ] │ |   │ Your Store Name│
/// │ Store address               [●  ]    │ |   │ ...            │
/// │ Contact number              [●  ]    │ |   └────────────────┘
/// │ Paper width   [ 58mm | 80mm ]        │ |
/// └──────────────────────────────────────┘ |
/// ```
///
/// The preview shows the unsaved choices, so the owner sees the result
/// before saving. It uses a made-up order; nothing is saved from it.
class ReceiptSection extends StatefulWidget {
  final SettingsService settingsService;

  /// See StoreInfoSection.onUnsavedChanged.
  final ValueChanged<bool> onUnsavedChanged;

  const ReceiptSection({
    super.key,
    required this.settingsService,
    required this.onUnsavedChanged,
  });

  @override
  State<ReceiptSection> createState() => _ReceiptSectionState();
}

class _ReceiptSectionState extends State<ReceiptSection> {
  late final TextEditingController _footer = TextEditingController(
    text: _saved.footer,
  );
  late bool _showAddress = _saved.showAddress;
  late bool _showContact = _saved.showContact;
  late PaperWidth _paperWidth = _saved.paperWidth;
  bool _isSaving = false;

  /// The sample order in the preview, made once with today's date.
  late final Sale _sampleSale = _buildSampleSale(DateTime.now());

  ReceiptSettings get _saved => widget.settingsService.current.receipt;

  ReceiptSettings get _draft => ReceiptSettings(
    footer: _footer.text.trim(),
    showAddress: _showAddress,
    showContact: _showContact,
    paperWidth: _paperWidth,
  );

  bool get _hasChanges => _draft != _saved;

  @override
  void dispose() {
    _footer.dispose();
    super.dispose();
  }

  /// Runs [change] (which updates one of the fields above) and redraws,
  /// so the preview follows every keystroke and tap.
  void _edit(VoidCallback change) {
    setState(change);
    widget.onUnsavedChanged(_hasChanges);
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    try {
      final service = widget.settingsService;
      await service.save(service.current.copyWith(receipt: _draft));
      if (!mounted) return;
      widget.onUnsavedChanged(false);
      _showMessage('Receipt settings saved.');
    } catch (error, stackTrace) {
      debugPrint('Could not save receipt settings: $error\n$stackTrace');
      if (mounted) _showMessage('Could not save. Try again.');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _discard() {
    final saved = _saved;
    setState(() {
      _footer.text = saved.footer;
      _showAddress = saved.showAddress;
      _showContact = saved.showContact;
      _paperWidth = saved.paperWidth;
    });
    widget.onUnsavedChanged(false);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final preview = widget.settingsService.current.copyWith(receipt: _draft);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SettingsPage(
            title: 'Receipt',
            subtitle:
                'What prints on every receipt. The preview updates '
                'as you make changes.',
            hasChanges: _hasChanges,
            isSaving: _isSaving,
            onSave: _save,
            onDiscard: _discard,
            children: [
              SectionCard(
                padding: const EdgeInsets.all(AppSpacing.s24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppTextField(
                      label: 'Footer message',
                      controller: _footer,
                      hintText: 'e.g. Salamat po! Come again.',
                      textCapitalization: TextCapitalization.sentences,
                      inputFormatters: [
                        LengthLimitingTextInputFormatter(
                          ReceiptSettings.maxFooterLength,
                        ),
                      ],
                      onChanged: (_) => _edit(() {}),
                    ),
                    const SizedBox(height: AppSpacing.s8),
                    Text(
                      'Prints under "This is an order slip, not an official '
                      'receipt". That line always prints and can\'t be '
                      'turned off.',
                      style: AppTextStyles.caption,
                    ),
                    const SizedBox(height: AppSpacing.s24),
                    Text('Print on receipt', style: AppTextStyles.label),
                    SettingsSwitchRow(
                      label: 'Store address',
                      value: _showAddress,
                      onChanged: (value) => _edit(() => _showAddress = value),
                    ),
                    SettingsSwitchRow(
                      label: 'Contact number',
                      value: _showContact,
                      onChanged: (value) => _edit(() => _showContact = value),
                    ),
                    const SizedBox(height: AppSpacing.s24),
                    Text('Paper width', style: AppTextStyles.label),
                    const SizedBox(height: AppSpacing.s8),
                    SegmentedControl<PaperWidth>(
                      segments: [
                        for (final width in PaperWidth.values)
                          Segment(value: width, label: width.label),
                      ],
                      selected: _paperWidth,
                      onChanged: (value) => _edit(() => _paperWidth = value),
                    ),
                    const SizedBox(height: AppSpacing.s8),
                    Text(
                      'Most small Bluetooth printers use 58mm paper. Check '
                      'the width of your paper roll.',
                      style: AppTextStyles.caption,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        ReceiptPreviewPanel(
          text: formatReceipt(_sampleSale, preview),
          paperWidth: _paperWidth,
        ),
      ],
    );
  }
}

/// A made-up, already-paid order for the preview: two drinks and a pastry,
/// paid in cash. All amounts in centavos.
Sale _buildSampleSale(DateTime now) {
  const items = [
    SaleItem(
      menuItemId: 'sample-latte',
      name: 'Spanish Latte',
      sizeName: 'Large',
      unitPrice: 16500, // ₱150.00 + ₱15.00 extra shot
      quantity: 2,
      addOns: [SaleAddOn(name: 'Extra shot', price: 1500)],
    ),
    SaleItem(
      menuItemId: 'sample-ensaymada',
      name: 'Ensaymada',
      unitPrice: 6500,
      quantity: 1,
    ),
  ];
  final total = items.fold(0, (sum, item) => sum + item.lineTotal);
  return Sale(
    id: 24,
    createdAt: now,
    subtotal: total,
    total: total,
    items: items,
    payment: Payment.cash(cashReceived: 50000, changeAmount: 50000 - total),
  );
}
