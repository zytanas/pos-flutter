import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/cart_item.dart';
import 'package:pos_flutter/models/discount.dart';
import 'package:pos_flutter/models/payment.dart';
import 'package:pos_flutter/models/sale.dart';
import 'package:pos_flutter/services/database_service.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/utils/checkout_math.dart';
import 'package:pos_flutter/utils/currency.dart';
import 'package:pos_flutter/widgets/app_button.dart';
import 'package:pos_flutter/widgets/app_switch.dart';
import 'package:pos_flutter/widgets/app_text_field.dart';
import 'package:pos_flutter/widgets/number_keypad.dart';
import 'package:pos_flutter/widgets/section_card.dart';
import 'package:pos_flutter/widgets/segmented_control.dart';

/// Quick bill buttons next to the keypad, in centavos (₱100, ₱200, ...).
const List<int> _quickCashAmounts = [10000, 20000, 50000, 100000];

/// Most digits the cash amount can have, in whole pesos: ₱9,999,999.
const int _maxCashPesoDigits = 7;

/// Opens the payment dialog for the current cart.
///
/// Returns the saved [Sale] (with its order number in `id`) when the cashier
/// confirms, or `null` when they cancel. Nothing is saved on cancel.
///
/// Tapping outside the dialog does nothing (`barrierDismissible: false`),
/// so a stray tap during a rush can't throw away what the cashier typed.
///
/// [startWithDiscount] opens it with the Senior/PWD discount already
/// switched on (the "Add Senior / PWD discount" row on the order screen).
///
/// [vatRegistered] comes from Settings → Discounts & VAT and decides how the
/// Senior/PWD discount is worked out (see calculateSeniorPwdDiscount).
Future<Sale?> showPaymentDialog({
  required BuildContext context,
  required List<CartItem> cartItems,
  required DatabaseService databaseService,
  required bool vatRegistered,
  bool startWithDiscount = false,
}) {
  return showDialog<Sale>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => PaymentDialog(
      cartItems: cartItems,
      databaseService: databaseService,
      vatRegistered: vatRegistered,
      startWithDiscount: startWithDiscount,
    ),
  );
}

/// The checkout dialog: totals and the Senior/PWD discount on the left,
/// payment method and cash/change on the right, Cancel/Confirm at the bottom.
///
/// The dialog saves the sale itself. That way, if saving fails, it stays
/// open with everything the cashier typed, and they can just try again.
class PaymentDialog extends StatefulWidget {
  final List<CartItem> cartItems;
  final DatabaseService databaseService;

  /// Whether the Senior/PWD discount switch starts on.
  final bool startWithDiscount;

  /// True for a VAT-registered store: the Senior/PWD discount removes the
  /// VAT first, then takes 20% off.
  final bool vatRegistered;

  const PaymentDialog({
    super.key,
    required this.cartItems,
    required this.databaseService,
    this.vatRegistered = false,
    this.startWithDiscount = false,
  });

  @override
  State<PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<PaymentDialog> {
  PaymentMethod _method = PaymentMethod.cash;

  // Dart note: `late` delays setting this until it's first read. By then
  // the dialog is on screen and `widget` (its settings) is available.
  late bool _discountOn = widget.startWithDiscount;
  DiscountType _discountType = DiscountType.seniorCitizen;

  /// Cash handed over, in centavos, entered with the on-screen keypad.
  /// `null` until the cashier enters something.
  ///
  /// The keypad types whole pesos (there's no "." key: customers pay with
  /// bills and coins). Only the "Exact" button can set centavos, when the
  /// total has them (e.g. ₱276.40 after a discount).
  int? _cashReceived;

  /// True right after a quick bill button set the amount. The next keypad
  /// press then starts a new amount instead of adding digits to it:
  /// tapping ₱500 then 5-5-0 gives ₱550, not ₱500,550.
  bool _cashFromQuickButton = false;

  /// Flutter note: a TextEditingController holds a text field's current
  /// text, a bit like `v-model` in Vue but as an object you keep yourself.
  /// Read it with `controller.text`, set it with `controller.text = '...'`.
  /// Controllers must be cleaned up in `dispose()` (see below).
  final _gcashReferenceController = TextEditingController();
  final _discountNameController = TextEditingController();
  final _discountIdController = TextEditingController();

  bool _isSaving = false;
  String? _saveError;

  /// Flutter note: `dispose()` runs once when the dialog closes, like Vue's
  /// `unmounted()`. Anything we created that holds resources (controllers,
  /// timers, ...) gets released here.
  @override
  void dispose() {
    _gcashReferenceController.dispose();
    _discountNameController.dispose();
    _discountIdController.dispose();
    super.dispose();
  }

  // ---------- Computed values ----------
  // These getters are re-read on every build, so the totals, change and
  // Confirm button always match what's on screen.

  int get _subtotal =>
      widget.cartItems.fold(0, (sum, cartItem) => sum + cartItem.lineTotal);

  /// The Senior/PWD discount as it would be applied (also while it's off,
  /// so the parts are always at hand).
  SeniorPwdDiscount get _seniorPwd => calculateSeniorPwdDiscount(
    _subtotal,
    vatRegistered: widget.vatRegistered,
  );

  /// Everything taken off: the VAT exemption (if any) plus the 20%.
  int get _discountAmount => _discountOn ? _seniorPwd.total : 0;

  int get _totalDue => _subtotal - _discountAmount;

  /// Change to give, or null if no cash is entered or it isn't enough.
  int? get _change {
    final cash = _cashReceived;
    if (cash == null) return null;
    return calculateChange(totalDue: _totalDue, cashReceived: cash);
  }

  /// Why Confirm can't be pressed yet, or null if it can.
  /// Shown next to the button so the cashier knows what's missing.
  String? get _missingInfo {
    if (_discountOn) {
      if (_discountNameController.text.trim().isEmpty) {
        return "Enter the customer's name for the discount.";
      }
      if (_discountIdController.text.trim().isEmpty) {
        return "Enter the customer's ${_discountType.label} ID number.";
      }
    }
    if (_method == PaymentMethod.cash) {
      if (_cashReceived == null) return 'Enter the cash received.';
      if (_change == null) return 'Cash received is less than the total.';
    }
    return null;
  }

  bool get _canConfirm => !_isSaving && _missingInfo == null;

  // ---------- Actions ----------

  /// Flutter note: calling `setState(() {})` with nothing inside still tells
  /// Flutter "something changed, redraw". We use it after a text field
  /// changes, because the controller already holds the new text.
  void _refresh() => setState(() {});

  /// A quick bill button ("Exact", "₱500", ...) was tapped.
  void _setCashReceived(int centavos) {
    setState(() {
      _cashReceived = centavos;
      _cashFromQuickButton = true;
    });
  }

  /// A digit key ("0"–"9" or "00") was tapped: add it to the end of the
  /// amount, like a calculator. 5 → ₱5, then 0 → ₱50, then 00 → ₱5,000.
  void _onKeypadDigits(String digits) {
    final cash = _cashReceived;
    // The whole pesos typed so far, as text ("" if nothing yet).
    final typedSoFar = (cash == null || _cashFromQuickButton)
        ? ''
        : '${cash ~/ 100}';
    // int.parse also drops leading zeros: "0" + "5" → 5.
    final pesos = int.parse('$typedSoFar$digits');

    // Ignore the key if the amount would get too long.
    if (pesos.toString().length > _maxCashPesoDigits) return;

    setState(() {
      _cashReceived = pesos * 100;
      _cashFromQuickButton = false;
    });
  }

  /// ⌫ removes the last digit typed. Right after a quick bill button it
  /// clears the amount instead, since the cashier didn't type those digits.
  void _onKeypadBackspace() {
    final cash = _cashReceived;
    setState(() {
      if (cash == null || _cashFromQuickButton) {
        _cashReceived = null;
      } else {
        final pesos = cash ~/ 100 ~/ 10; // ₱550 → ₱55
        _cashReceived = pesos == 0 ? null : pesos * 100;
      }
      _cashFromQuickButton = false;
    });
  }

  void _onKeypadClear() {
    setState(() {
      _cashReceived = null;
      _cashFromQuickButton = false;
    });
  }

  Future<void> _confirm() async {
    if (!_canConfirm) return;

    // Dart note: the `!` after `_cashReceived` and `_change` means "I know
    // this isn't null here". `_canConfirm` already checked both for cash.
    // If we were ever wrong, the app would stop with an error right here
    // instead of saving a sale with a missing amount.
    final payment = switch (_method) {
      PaymentMethod.cash => Payment.cash(
        cashReceived: _cashReceived!,
        changeAmount: _change!,
      ),
      PaymentMethod.gcash => Payment.gcash(
        gcashReference: _textOrNull(_gcashReferenceController),
      ),
    };

    final discount = _discountOn
        ? Discount(
            type: _discountType,
            amount: _discountAmount,
            vatExempt: _seniorPwd.vatExempt,
            customerName: _discountNameController.text.trim(),
            idNumber: _discountIdController.text.trim(),
          )
        : null;

    final sale = Sale.fromCart(
      widget.cartItems,
      payment: payment,
      discount: discount,
    );

    setState(() {
      _isSaving = true;
      _saveError = null;
    });

    // Grab the navigator now: after an `await`, `context` might no longer
    // be safe to use.
    final navigator = Navigator.of(context);
    try {
      final saleId = await widget.databaseService.insertSale(sale);
      // Close the dialog and hand the saved sale back to the order screen.
      // Read it back, so it has what the database added (the cashier's
      // name for the receipt).
      final saved = await widget.databaseService.getSale(saleId);
      navigator.pop(saved ?? sale.withId(saleId));
    } catch (error, stackTrace) {
      debugPrint('Could not save sale: $error\n$stackTrace');
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _saveError = 'Could not save the order. Please try again.';
      });
    }
  }

  /// The trimmed text of a field, or null if it's blank (so we save NULL
  /// in the database instead of an empty string).
  String? _textOrNull(TextEditingController controller) {
    final text = controller.text.trim();
    return text.isEmpty ? null : text;
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    // Flutter note: PopScope controls the Android back button/gesture.
    // While saving, back is blocked: closing the dialog mid-save could
    // save the sale without clearing the cart.
    return PopScope(
      canPop: !_isSaving,
      child: Dialog(
        insetPadding: const EdgeInsets.all(AppSpacing.s24),
        // Clip so the grey summary panel follows the dialog's round corners.
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          // At most 1000×680. If the Android keyboard opens (for the name,
          // ID or GCash fields), the dialog gets shorter and its content
          // scrolls instead of overflowing.
          constraints: const BoxConstraints(
            maxWidth: AppSizes.paymentDialogWidth,
            maxHeight: AppSizes.paymentDialogHeight,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: AppSizes.paymentSummaryWidth,
                child: _buildSummaryPanel(),
              ),
              Expanded(child: _buildPaymentPanel()),
            ],
          ),
        ),
      ),
    );
  }

  // ---------- Left: order summary and discount ----------

  Widget _buildSummaryPanel() {
    final itemCount = widget.cartItems.fold(
      0,
      (sum, cartItem) => sum + cartItem.quantity,
    );

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.panel,
        border: Border(
          right: BorderSide(
            color: AppColors.border,
            width: AppSizes.borderWidth,
          ),
        ),
      ),
      padding: const EdgeInsets.all(AppSpacing.s24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Payment', style: AppTextStyles.title),
          // Dine in / Takeout comes in phase 12; every order is Dine in
          // until then.
          Text(
            '$itemCount ${itemCount == 1 ? 'item' : 'items'} · Dine in',
            style: AppTextStyles.body.copyWith(color: AppColors.muted),
          ),
          const SizedBox(height: AppSpacing.s16),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final cartItem in widget.cartItems) ...[
                    _buildAmountRow(
                      '${cartItem.quantity}× ${cartItem.menuItem.name}',
                      formatPeso(cartItem.lineTotal),
                      labelStyle: AppTextStyles.body,
                      amountStyle: AppTextStyles.body,
                    ),
                    // Size and add-ons, e.g. "Large · Oat milk +₱35".
                    if (cartItem.optionsSummary.isNotEmpty)
                      Text(
                        cartItem.optionsSummary,
                        style: AppTextStyles.caption,
                      ),
                    const SizedBox(height: AppSpacing.s8),
                  ],
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpacing.s8),
                    child: Divider(),
                  ),
                  _buildAmountRow('Subtotal', formatPeso(_subtotal)),
                  // Dart note: `if` inside a list adds the items only when
                  // true, like `v-if` in a Vue template. `...[a, b]` adds
                  // several at once.
                  if (_discountOn) ...[
                    // VAT-registered stores: the VAT removed comes first,
                    // on its own line, so the 20% is clearly on the price
                    // without VAT.
                    if (_seniorPwd.vatExempt > 0) ...[
                      const SizedBox(height: AppSpacing.s8),
                      _buildAmountRow(
                        'Less VAT ($vatPercent%)',
                        '−${formatPeso(_seniorPwd.vatExempt)}',
                        amountStyle: AppTextStyles.item.copyWith(
                          color: AppColors.success,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.s8),
                    _buildAmountRow(
                      '${_discountType.label} discount '
                          '($seniorPwdDiscountPercent%)',
                      '−${formatPeso(_seniorPwd.discount)}',
                      amountStyle: AppTextStyles.item.copyWith(
                        color: AppColors.success,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.s16),
                  _buildDiscountCard(),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          const Text('Total due', style: AppTextStyles.label),
          Align(
            alignment: Alignment.centerLeft,
            child: _fitWidth(
              Text(formatPeso(_totalDue), style: AppTextStyles.display.tabular),
            ),
          ),
        ],
      ),
    );
  }

  /// A label on the left and an amount on the right. Labels are grey
  /// unless a style is given; amounts are ink and semibold.
  Widget _buildAmountRow(
    String label,
    String amount, {
    TextStyle? labelStyle,
    TextStyle? amountStyle,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Expanded: the label takes the space the amount doesn't need, and
        // wraps onto a second line if it's too long, instead of overflowing.
        Expanded(
          child: Text(
            label,
            style:
                labelStyle ??
                AppTextStyles.body.copyWith(color: AppColors.text2),
          ),
        ),
        const SizedBox(width: AppSpacing.s8),
        Text(amount, style: (amountStyle ?? AppTextStyles.item).tabular),
      ],
    );
  }

  /// White card: "Senior / PWD discount" switch, and when it's on, the
  /// Senior Citizen / PWD choice plus the customer's name and ID.
  Widget _buildDiscountCard() {
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The whole row toggles the switch, not just the small switch,
          // so it's an easy target.
          InkWell(
            onTap: () => setState(() => _discountOn = !_discountOn),
            borderRadius: AppRadius.input,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Senior / PWD discount',
                        style: AppTextStyles.item,
                      ),
                      if (!_discountOn)
                        Text(
                          widget.vatRegistered
                              ? 'VAT-exempt + $seniorPwdDiscountPercent% off '
                                    '· needs name and ID'
                              : '$seniorPwdDiscountPercent% off '
                                    '· needs name and ID',
                          style: AppTextStyles.caption,
                        ),
                    ],
                  ),
                ),
                AppSwitch(
                  value: _discountOn,
                  semanticLabel: 'Senior / PWD discount',
                  onChanged: (value) => setState(() => _discountOn = value),
                ),
              ],
            ),
          ),
          if (_discountOn) ...[
            const SizedBox(height: AppSpacing.s12),
            SegmentedControl<DiscountType>(
              segments: [
                for (final type in DiscountType.values)
                  Segment(value: type, label: type.label),
              ],
              selected: _discountType,
              onChanged: (type) => setState(() => _discountType = type),
            ),
            const SizedBox(height: AppSpacing.s16),
            AppTextField(
              label: 'Customer name',
              controller: _discountNameController,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              onChanged: (_) => _refresh(),
            ),
            const SizedBox(height: AppSpacing.s12),
            AppTextField(
              label: '${_discountType.label} ID number',
              controller: _discountIdController,
              onChanged: (_) => _refresh(),
            ),
          ],
        ],
      ),
    );
  }

  // ---------- Right: payment method, cash/GCash, buttons ----------

  Widget _buildPaymentPanel() {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.s24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedControl<PaymentMethod>(
            height: AppSizes.button,
            segments: [
              for (final method in PaymentMethod.values)
                Segment(value: method, label: method.label),
            ],
            selected: _method,
            onChanged: (method) => setState(() => _method = method),
          ),
          const SizedBox(height: AppSpacing.s16),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _method == PaymentMethod.cash
                    ? _buildCashSection()
                    : _buildGcashSection(),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          _buildActions(),
        ],
      ),
    );
  }

  /// Cash received and change side by side, the quick bill buttons, then
  /// the keypad:
  ///
  ///   [ Cash received  ₱1,000.00 ] [ Change  ₱500.00 ]
  ///   [Exact] [₱100] [₱200] [₱500] [₱1,000]
  ///   [            keypad           ]
  ///
  /// Everything is inside the dialog, so the Android keyboard never opens
  /// for cash and nothing gets covered.
  List<Widget> _buildCashSection() {
    final cash = _cashReceived;

    return [
      Row(
        children: [
          Expanded(
            child: _buildDisplayBox(
              label: 'Cash received',
              amount: cash == null ? '₱0.00' : formatPeso(cash),
              background: AppColors.surface,
              border: AppColors.borderStrong,
              labelColor: AppColors.text2,
              amountColor: cash == null
                  ? AppColors.borderStrong
                  : AppColors.ink,
            ),
          ),
          const SizedBox(width: AppSpacing.s16),
          Expanded(child: _buildChange()),
        ],
      ),
      const SizedBox(height: AppSpacing.s16),
      Row(
        children: [
          Expanded(child: _buildQuickCashButton('Exact', _totalDue)),
          for (final amount in _quickCashAmounts) ...[
            const SizedBox(width: AppSpacing.s8),
            Expanded(
              // "₱1,000": bills have no centavos.
              child: _buildQuickCashButton(formatPesoCompact(amount), amount),
            ),
          ],
        ],
      ),
      const SizedBox(height: AppSpacing.s16),
      NumberKeypad(
        onDigits: _onKeypadDigits,
        onBackspace: _onKeypadBackspace,
        onClear: _onKeypadClear,
      ),
    ];
  }

  /// A bill smaller than the total can't pay for the order, so its button
  /// is disabled.
  Widget _buildQuickCashButton(String label, int amount) {
    return AppButton(
      label: label,
      variant: AppButtonVariant.secondary,
      size: AppButtonSize.small,
      onPressed: amount >= _totalDue ? () => _setCashReceived(amount) : null,
    );
  }

  /// "Change ₱155.00" on green, "Short by ₱45.00" on red, or an empty grey
  /// box before any cash is entered.
  Widget _buildChange() {
    final cash = _cashReceived;
    final change = _change;

    if (cash == null) {
      return _buildDisplayBox(
        label: 'Change',
        amount: '—',
        background: AppColors.tile,
        labelColor: AppColors.muted,
        amountColor: AppColors.muted,
      );
    }
    if (change == null) {
      return _buildDisplayBox(
        label: 'Short by',
        amount: formatPeso(_totalDue - cash),
        background: AppColors.dangerSoft,
        labelColor: AppColors.danger,
        amountColor: AppColors.danger,
      );
    }
    return _buildDisplayBox(
      label: 'Change',
      amount: formatPeso(change),
      background: AppColors.successSoft,
      labelColor: AppColors.success,
      amountColor: AppColors.success,
    );
  }

  /// A box with a small label on top and a big amount under it, like the
  /// display on a cash register.
  Widget _buildDisplayBox({
    required String label,
    required String amount,
    required Color background,
    required Color labelColor,
    required Color amountColor,
    Color? border,
  }) {
    return Container(
      height: AppSizes.cashDisplayHeight,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s16,
        vertical: AppSpacing.s8,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRadius.card,
        border: border == null
            ? null
            : Border.all(color: border, width: AppSizes.borderWidth),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: AppTextStyles.label.copyWith(color: labelColor)),
          // Expanded gives the amount all the height under the label, and
          // _fitWidth shrinks it if it's too big for that space (very big
          // amounts) instead of overflowing.
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: _fitWidth(
                Text(
                  amount,
                  style: AppTextStyles.cashAmount.copyWith(color: amountColor),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildGcashSection() {
    return [
      Container(
        padding: const EdgeInsets.all(AppSpacing.s16),
        decoration: BoxDecoration(
          color: AppColors.infoSoft,
          borderRadius: AppRadius.card,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.info_outline,
              size: AppSizes.icon,
              color: AppColors.info,
            ),
            const SizedBox(width: AppSpacing.s12),
            Expanded(
              child: Text(
                "Check the customer's GCash confirmation for the exact "
                '${formatPeso(_totalDue)} before confirming.',
                style: AppTextStyles.body.copyWith(color: AppColors.info),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.s16),
      AppTextField(
        label: 'GCash reference no. (optional)',
        controller: _gcashReferenceController,
        keyboardType: TextInputType.number,
        onChanged: (_) => _refresh(),
      ),
    ];
  }

  /// Why Confirm is disabled (if it is), then Cancel and Confirm payment.
  Widget _buildActions() {
    final saveError = _saveError;
    final missingInfo = _isSaving ? null : _missingInfo;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (saveError != null || missingInfo != null) ...[
          Text(
            saveError ?? missingInfo!,
            textAlign: TextAlign.right,
            // A failed save is an error (red); missing info is a hint.
            style: saveError != null
                ? AppTextStyles.label.copyWith(color: AppColors.danger)
                : AppTextStyles.label.copyWith(color: AppColors.muted),
          ),
          const SizedBox(height: AppSpacing.s8),
        ],
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: 'Cancel',
                variant: AppButtonVariant.secondary,
                size: AppButtonSize.large,
                onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
              ),
            ),
            const SizedBox(width: AppSpacing.s16),
            Expanded(
              flex: 3,
              child: AppButton(
                label: _isSaving ? 'Saving…' : 'Confirm payment',
                variant: AppButtonVariant.charge,
                size: AppButtonSize.large,
                onPressed: _canConfirm ? _confirm : null,
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Shows [child] at its normal size, but shrinks it if it's too wide for
  /// the space it's given, instead of overflowing. Used for big amounts.
  ///
  /// Flutter note: FittedBox scales its child like CSS
  /// `object-fit: scale-down`.
  Widget _fitWidth(Widget child) {
    return FittedBox(fit: BoxFit.scaleDown, child: child);
  }
}
