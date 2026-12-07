import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/services/settings_service.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/utils/checkout_math.dart';
import 'package:pos_flutter/utils/currency.dart';
import 'package:pos_flutter/widgets/section_card.dart';
import 'package:pos_flutter/widgets/settings_page.dart';

/// Settings → Discounts & VAT: the "VAT-registered business" switch, and a
/// worked example of the Senior Citizen / PWD discount that follows it.
///
/// ```
/// ┌──────────────────────────────────────────────┐
/// │ VAT-registered business              [  ○]   │
/// └──────────────────────────────────────────────┘
/// ┌ Senior Citizen / PWD discount ───────────────┐
/// │ Example: a ₱100.00 order                     │
/// │ Menu price                         ₱100.00   │
/// │ Discount (20%)                     −₱20.00   │
/// │ Customer pays                       ₱80.00   │
/// └──────────────────────────────────────────────┘
/// ⓘ Confirm VAT rules with your accountant.
/// ```
///
/// The example uses the same math as the payment dialog
/// (calculateSeniorPwdDiscount), so it always shows what the app will do.
class DiscountsSection extends StatefulWidget {
  final SettingsService settingsService;

  /// See StoreInfoSection.onUnsavedChanged.
  final ValueChanged<bool> onUnsavedChanged;

  const DiscountsSection({
    super.key,
    required this.settingsService,
    required this.onUnsavedChanged,
  });

  @override
  State<DiscountsSection> createState() => _DiscountsSectionState();
}

class _DiscountsSectionState extends State<DiscountsSection> {
  /// The example order in the worked example: ₱100.00, in centavos.
  static const int _examplePrice = 10000;

  late bool _vatRegistered = _saved;
  bool _isSaving = false;

  bool get _saved => widget.settingsService.current.vatRegistered;

  bool get _hasChanges => _vatRegistered != _saved;

  void _setVatRegistered(bool value) {
    setState(() => _vatRegistered = value);
    widget.onUnsavedChanged(_hasChanges);
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    try {
      final service = widget.settingsService;
      await service.save(
        service.current.copyWith(vatRegistered: _vatRegistered),
      );
      if (!mounted) return;
      widget.onUnsavedChanged(false);
      _showMessage('Discount settings saved.');
    } catch (error, stackTrace) {
      debugPrint('Could not save discount settings: $error\n$stackTrace');
      if (mounted) _showMessage('Could not save. Try again.');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _discard() {
    setState(() => _vatRegistered = _saved);
    widget.onUnsavedChanged(false);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return SettingsPage(
      title: 'Discounts & VAT',
      subtitle: 'How the Senior Citizen / PWD discount is worked out.',
      hasChanges: _hasChanges,
      isSaving: _isSaving,
      onSave: _save,
      onDiscard: _discard,
      children: [
        SectionCard(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s24,
            vertical: AppSpacing.s8,
          ),
          child: SettingsSwitchRow(
            label: 'VAT-registered business',
            caption:
                'Turn on if your store is VAT-registered with the BIR and '
                'your menu prices include $vatPercent% VAT.',
            value: _vatRegistered,
            onChanged: _setVatRegistered,
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        SectionCard(
          padding: const EdgeInsets.all(AppSpacing.s24),
          child: _buildExample(),
        ),
        const SizedBox(height: AppSpacing.s16),
        _buildAccountantNote(),
      ],
    );
  }

  /// The worked example for a ₱100.00 order, following the switch.
  Widget _buildExample() {
    final result = calculateSeniorPwdDiscount(
      _examplePrice,
      vatRegistered: _vatRegistered,
    );
    final withoutVat = _examplePrice - result.vatExempt;
    final pays = _examplePrice - result.total;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroupTitle(
          title: 'Senior Citizen / PWD discount',
          description: _vatRegistered
              ? 'VAT is removed first (price ÷ 1.12), then '
                    '$seniorPwdDiscountPercent% is taken off. The customer '
                    'pays no VAT.'
              : 'A flat $seniorPwdDiscountPercent% off the order total.',
        ),
        Text(
          'Example: a ${formatPeso(_examplePrice)} order',
          style: AppTextStyles.label,
        ),
        const SizedBox(height: AppSpacing.s8),
        _exampleRow('Menu price', formatPeso(_examplePrice)),
        if (_vatRegistered) ...[
          _exampleRow(
            'Less VAT ($vatPercent%)',
            '−${formatPeso(result.vatExempt)}',
          ),
          _exampleRow('Price without VAT', formatPeso(withoutVat)),
          _exampleRow(
            'Discount ($seniorPwdDiscountPercent% of '
                '${formatPeso(withoutVat)})',
            '−${formatPeso(result.discount)}',
          ),
        ] else
          _exampleRow(
            'Discount ($seniorPwdDiscountPercent%)',
            '−${formatPeso(result.discount)}',
          ),
        const Divider(height: AppSpacing.s24),
        _exampleRow('Customer pays', formatPeso(pays), isTotal: true),
        const SizedBox(height: AppSpacing.s12),
        Text(
          'The discount rate is fixed at $seniorPwdDiscountPercent% for now.',
          style: AppTextStyles.caption,
        ),
      ],
    );
  }

  Widget _exampleRow(String label, String amount, {bool isTotal = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: isTotal
                  ? AppTextStyles.item
                  : AppTextStyles.body.copyWith(color: AppColors.text2),
            ),
          ),
          const SizedBox(width: AppSpacing.s16),
          Text(
            amount,
            style:
                (isTotal ? AppTextStyles.heading : AppTextStyles.item).tabular,
          ),
        ],
      ),
    );
  }

  /// The amber note: the app's VAT math should be checked by a
  /// professional before the store relies on it.
  Widget _buildAccountantNote() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s16),
      decoration: BoxDecoration(
        color: AppColors.accentSoft,
        borderRadius: AppRadius.card,
      ),
      child: Row(
        children: [
          const Icon(
            Icons.info_outline,
            size: AppSizes.icon,
            color: AppColors.accentInk,
          ),
          const SizedBox(width: AppSpacing.s12),
          Expanded(
            child: Text(
              'Confirm VAT rules with your accountant.',
              style: AppTextStyles.item.copyWith(color: AppColors.accentInk),
            ),
          ),
        ],
      ),
    );
  }
}
