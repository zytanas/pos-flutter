import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/payment.dart';
import 'package:pos_flutter/models/sale.dart';
import 'package:pos_flutter/models/sale_reversal.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/utils/currency.dart';
import 'package:pos_flutter/utils/order_number.dart';
import 'package:pos_flutter/widgets/app_button.dart';
import 'package:pos_flutter/widgets/app_text_field.dart';
import 'package:pos_flutter/widgets/option_chip.dart';

/// What the owner picked in the dialog.
class ReversalChoice {
  final ReversalReason reason;

  /// The typed note for "Other", or null.
  final String? note;

  const ReversalChoice({required this.reason, this.note});
}

/// The first step of a void or refund: pick a reason and confirm the
/// amount. Returns the choice, or null on Cancel. The owner PIN is asked
/// next (showOwnerApprovalDialog), and only then is anything saved.
///
/// ```
///  Refund order #0024
///  Gives the whole amount back. ...
///  ┌───────────────────────────────────┐
///  │ Return ₱500.00 to the customer    │
///  └───────────────────────────────────┘
///  Reason
///  (Wrong item) (Customer changed mind) (Duplicate order) ...
///                          [Cancel] [Refund ₱500.00]
/// ```
Future<ReversalChoice?> showReverseSaleDialog({
  required BuildContext context,
  required Sale sale,
  required ReversalType type,
}) {
  return showDialog<ReversalChoice>(
    context: context,
    builder: (_) => ReverseSaleDialog(sale: sale, type: type),
  );
}

class ReverseSaleDialog extends StatefulWidget {
  final Sale sale;
  final ReversalType type;

  const ReverseSaleDialog({super.key, required this.sale, required this.type});

  @override
  State<ReverseSaleDialog> createState() => _ReverseSaleDialogState();
}

class _ReverseSaleDialogState extends State<ReverseSaleDialog> {
  ReversalReason? _reason;
  final TextEditingController _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  bool get _isVoid => widget.type == ReversalType.voidSale;

  /// A reason is picked, and "Other" has a note.
  bool get _canConfirm {
    final reason = _reason;
    if (reason == null) return false;
    return reason != ReversalReason.other || _note.text.trim().isNotEmpty;
  }

  void _confirm() {
    final reason = _reason;
    if (reason == null || !_canConfirm) return;
    final note = _note.text.trim();
    Navigator.of(context).pop(
      ReversalChoice(
        reason: reason,
        // Only "Other" asks for a note.
        note: reason == ReversalReason.other ? note : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sale = widget.sale;
    final orderNumber = formatOrderNumber(sale.id!);
    final amount = formatPeso(sale.total);

    return AlertDialog(
      title: Text('${widget.type.label} order $orderNumber'),
      // Lets the content scroll when the keyboard is open for "Other".
      scrollable: true,
      content: SizedBox(
        width: AppSizes.reverseDialogWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _isVoid
                  ? 'Cancels the whole order. It stays in Sales history, '
                        'marked Voided, and is left out of sales totals.'
                  : 'Gives the whole amount back. The order stays in Sales '
                        'history, marked Refunded, and is left out of sales '
                        'totals.',
              style: AppTextStyles.body.copyWith(color: AppColors.text2),
            ),
            const SizedBox(height: AppSpacing.s16),
            _buildAmountBox(amount),
            const SizedBox(height: AppSpacing.s24),
            Text('Reason', style: AppTextStyles.label),
            const SizedBox(height: AppSpacing.s8),
            Wrap(
              spacing: AppSpacing.s8,
              runSpacing: AppSpacing.s8,
              children: [
                for (final reason in ReversalReason.values)
                  OptionChip(
                    label: reason.label,
                    isSelected: reason == _reason,
                    onTap: () => setState(() => _reason = reason),
                  ),
              ],
            ),
            if (_reason == ReversalReason.other) ...[
              const SizedBox(height: AppSpacing.s16),
              AppTextField(
                label: 'What happened?',
                controller: _note,
                hintText: 'e.g. Card reader was down',
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                // Rebuild so the confirm button turns on as you type.
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _confirm(),
              ),
            ],
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.all(AppSpacing.s24),
      actions: [
        AppButton(
          label: 'Cancel',
          variant: AppButtonVariant.secondary,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          label: '${widget.type.label} $amount',
          variant: AppButtonVariant.danger,
          onPressed: _canConfirm ? _confirm : null,
        ),
      ],
    );
  }

  /// The amount, big, with what to do with the money.
  Widget _buildAmountBox(String amount) {
    final method = widget.sale.payment?.method;
    final message = switch ((_isVoid, method)) {
      (true, _) => '$amount will be voided',
      (false, PaymentMethod.gcash) =>
        'Send $amount back to the customer by GCash',
      // Cash, and very old sales without a recorded payment.
      (false, _) => 'Return $amount to the customer',
    };
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s16),
      decoration: BoxDecoration(
        color: _isVoid ? AppColors.dangerSoft : AppColors.accentSoft,
        borderRadius: AppRadius.card,
      ),
      child: Text(
        message,
        style: AppTextStyles.heading.tabular.copyWith(
          color: _isVoid ? AppColors.danger : AppColors.accentInk,
        ),
      ),
    );
  }
}
