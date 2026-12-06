import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/cart_item.dart';
import 'package:pos_flutter/models/discount.dart';
import 'package:pos_flutter/models/payment.dart';
import 'package:pos_flutter/models/sale.dart';
import 'package:pos_flutter/services/database_service.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/utils/checkout_math.dart';
import 'package:pos_flutter/utils/currency.dart';
import 'package:pos_flutter/widgets/number_keypad.dart';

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
Future<Sale?> showPaymentDialog({
  required BuildContext context,
  required List<CartItem> cartItems,
  required DatabaseService databaseService,
  bool startWithDiscount = false,
}) {
  return showDialog<Sale>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => PaymentDialog(
      cartItems: cartItems,
      databaseService: databaseService,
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

  const PaymentDialog({
    super.key,
    required this.cartItems,
    required this.databaseService,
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

  int get _discountAmount => _discountOn ? calculateDiscount(_subtotal) : 0;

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
      navigator.pop(sale.withId(saleId));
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
        insetPadding: const EdgeInsets.all(AppSpacing.lg),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppSpacing.paymentDialogMaxWidth,
          ),
          child: Column(
            // `min` makes the dialog only as tall as its content.
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.md,
                ),
                child: Text('Payment', style: AppTextStyles.dialogTitle),
              ),
              const Divider(height: 1),
              // Flexible + scroll view: if the Android keyboard (for the
              // discount name/ID fields) leaves too little room, the middle
              // part scrolls instead of overflowing.
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Left 4/11 for the totals, right 7/11 for payment
                      // (it holds the keypad, so it needs more room).
                      Expanded(flex: 4, child: _buildLeftColumn()),
                      const SizedBox(width: AppSpacing.xl),
                      Expanded(flex: 7, child: _buildRightColumn()),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1),
              _buildActions(),
            ],
          ),
        ),
      ),
    );
  }

  /// Totals and the Senior Citizen / PWD discount.
  Widget _buildLeftColumn() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildTotalsBox(),
        const SizedBox(height: AppSpacing.lg),
        const Text('DISCOUNT', style: AppTextStyles.sectionLabel),
        const SizedBox(height: AppSpacing.xs),
        SwitchListTile(
          value: _discountOn,
          onChanged: (value) => setState(() => _discountOn = value),
          contentPadding: EdgeInsets.zero,
          title: const Text(
            'Senior Citizen / PWD',
            style: AppTextStyles.amountLine,
          ),
          subtitle: const Text(
            '$seniorPwdDiscountPercent% off',
            style: AppTextStyles.body,
          ),
        ),
        // Dart note: `if` inside a list adds the items only when true, like
        // `v-if` in a Vue template. `...[a, b]` adds several at once.
        if (_discountOn) ...[
          const SizedBox(height: AppSpacing.sm),
          _buildSegmented<DiscountType>(
            values: DiscountType.values,
            selected: _discountType,
            labelOf: (type) => type.label,
            onSelected: (type) => setState(() => _discountType = type),
          ),
          const SizedBox(height: AppSpacing.md),
          _buildTextField(
            controller: _discountNameController,
            label: 'Customer name',
            capitalization: TextCapitalization.words,
          ),
          const SizedBox(height: AppSpacing.md),
          _buildTextField(
            controller: _discountIdController,
            label: '${_discountType.label} ID number',
          ),
        ],
      ],
    );
  }

  Widget _buildTotalsBox() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppSpacing.radius),
      ),
      child: Column(
        children: [
          _buildAmountRow('Subtotal', formatPeso(_subtotal)),
          if (_discountOn) ...[
            const SizedBox(height: AppSpacing.xs),
            _buildAmountRow(
              'Discount ($seniorPwdDiscountPercent%)',
              '−${formatPeso(_discountAmount)}',
            ),
          ],
          const Divider(height: AppSpacing.lg),
          // The label sits above the amount (not beside it), so the big
          // number gets the full width of the column.
          const Align(
            alignment: Alignment.centerLeft,
            child: Text('Total due', style: AppTextStyles.totalDueLabel),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: _fitWidth(
              Text(formatPeso(_totalDue), style: AppTextStyles.totalDue),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAmountRow(String label, String amount) {
    return Row(
      children: [
        // Expanded: the label takes the space the amount doesn't need, and
        // wraps onto a second line if it's too long, instead of overflowing.
        Expanded(child: Text(label, style: AppTextStyles.amountLine)),
        Text(amount, style: AppTextStyles.amountLine),
      ],
    );
  }

  /// Payment method, then the cash or GCash details.
  Widget _buildRightColumn() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('PAYMENT METHOD', style: AppTextStyles.sectionLabel),
        const SizedBox(height: AppSpacing.sm),
        _buildSegmented<PaymentMethod>(
          values: PaymentMethod.values,
          selected: _method,
          labelOf: (method) => method.label,
          onSelected: (method) => setState(() => _method = method),
        ),
        const SizedBox(height: AppSpacing.md),
        if (_method == PaymentMethod.cash)
          ..._buildCashSection()
        else
          ..._buildGcashSection(),
      ],
    );
  }

  /// Cash received and change side by side, then the keypad with the quick
  /// bill buttons to its right:
  ///
  ///   [ Cash received  ₱500.00 ] [ Change  ₱155.00 ]
  ///   [        keypad          ] [Exact]
  ///   [                        ] [₱100] ... [₱1000]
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
              amount: cash == null
                  ? const Text('₱0.00', style: AppTextStyles.cashPlaceholder)
                  : Text(formatPeso(cash), style: AppTextStyles.cashInput),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: _buildChange()),
        ],
      ),
      const SizedBox(height: AppSpacing.sm),
      SizedBox(
        height: AppSpacing.cashKeypadHeight,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: NumberKeypad(
                onDigits: _onKeypadDigits,
                onBackspace: _onKeypadBackspace,
                onClear: _onKeypadClear,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            SizedBox(
              width: AppSpacing.quickCashColumnWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _buildQuickCashButton('Exact', _totalDue)),
                  for (final amount in _quickCashAmounts) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Expanded(
                      child: _buildQuickCashButton('₱${amount ~/ 100}', amount),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    ];
  }

  /// A bill smaller than the total can't pay for the order, so its button
  /// is disabled.
  Widget _buildQuickCashButton(String label, int amount) {
    return OutlinedButton(
      onPressed: amount >= _totalDue ? () => _setCashReceived(amount) : null,
      style: OutlinedButton.styleFrom(
        textStyle: AppTextStyles.button,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      ),
      child: Text(label),
    );
  }

  /// "Change ₱155.00" in green, or "Short by ₱45.00" in red.
  Widget _buildChange() {
    final cash = _cashReceived;
    final change = _change;

    if (cash == null) {
      return _buildDisplayBox(
        label: 'Change',
        amount: const Text('—', style: AppTextStyles.changeAmount),
      );
    }
    if (change == null) {
      return _buildDisplayBox(
        label: 'Short by',
        amount: Text(
          formatPeso(_totalDue - cash),
          style: AppTextStyles.shortAmount,
        ),
      );
    }
    return _buildDisplayBox(
      label: 'Change',
      amount: Text(formatPeso(change), style: AppTextStyles.changeAmount),
    );
  }

  /// A bordered box with a small label on top and a big amount on the
  /// right, like the display on a cash register.
  Widget _buildDisplayBox({required String label, required Widget amount}) {
    return Container(
      height: AppSpacing.cashDisplayHeight,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radius),
        border: Border.all(color: AppColors.border, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: AppTextStyles.sectionLabel),
          // Expanded gives the amount all the height under the label, and
          // _fitWidth shrinks it if it's too big for that space (very big
          // amounts, or a larger font later) instead of overflowing.
          Expanded(
            child: Align(
              alignment: Alignment.bottomRight,
              child: _fitWidth(amount),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildGcashSection() {
    return [
      _buildTextField(
        controller: _gcashReferenceController,
        label: 'GCash reference no. (optional)',
        keyboardType: TextInputType.number,
      ),
      const SizedBox(height: AppSpacing.md),
      const Text(
        "Check the customer's GCash confirmation for the exact total due "
        'before confirming.',
        style: AppTextStyles.body,
      ),
    ];
  }

  /// Cancel, the reason Confirm is disabled (if any), and Confirm.
  Widget _buildActions() {
    final message = _saveError ?? (_isSaving ? null : _missingInfo);

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          OutlinedButton(
            onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
            style: OutlinedButton.styleFrom(
              textStyle: AppTextStyles.button,
              minimumSize: const Size(160, AppSpacing.minTapTarget),
            ),
            child: const Text('Cancel'),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              message ?? '',
              textAlign: TextAlign.right,
              style: AppTextStyles.hint,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          FilledButton(
            onPressed: _canConfirm ? _confirm : null,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.charge,
              foregroundColor: AppColors.onCharge,
              textStyle: AppTextStyles.button,
              minimumSize: const Size(260, AppSpacing.chargeButtonHeight),
            ),
            child: _isSaving
                ? const SizedBox.square(
                    dimension: 28,
                    child: CircularProgressIndicator(color: AppColors.onCharge),
                  )
                : Text('Confirm ${formatPeso(_totalDue)}'),
          ),
        ],
      ),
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

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    TextInputType? keyboardType,
    TextCapitalization capitalization = TextCapitalization.none,
  }) {
    return TextField(
      controller: controller,
      onChanged: (_) => _refresh(),
      style: AppTextStyles.input,
      keyboardType: keyboardType,
      textCapitalization: capitalization,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    );
  }

  /// A row of large toggle buttons where exactly one is selected.
  /// Used for Cash/GCash and Senior Citizen/PWD.
  ///
  /// Dart note: `<T>` makes this a *generic* function: it works for any type
  /// T. Calling `_buildSegmented<PaymentMethod>(...)` fills T in, so
  /// `values`, `selected` and `onSelected` must all be PaymentMethods.
  /// (Like TypeScript generics, if you've seen those.)
  Widget _buildSegmented<T>({
    required List<T> values,
    required T selected,
    required String Function(T value) labelOf,
    required ValueChanged<T> onSelected,
  }) {
    return SegmentedButton<T>(
      segments: [
        for (final value in values)
          ButtonSegment<T>(value: value, label: Text(labelOf(value))),
      ],
      // SegmentedButton supports picking several, so it takes a Set.
      // `{selected}` is a Set with one value.
      selected: {selected},
      onSelectionChanged: (selection) => onSelected(selection.first),
      showSelectedIcon: false,
      style: SegmentedButton.styleFrom(
        textStyle: AppTextStyles.button,
        minimumSize: const Size(0, AppSpacing.minTapTarget),
      ),
    );
  }
}
