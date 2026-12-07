import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/discount.dart';
import 'package:pos_flutter/models/payment.dart';
import 'package:pos_flutter/models/sale_reversal.dart';
import 'package:pos_flutter/models/sales_history.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/utils/currency.dart';
import 'package:pos_flutter/utils/date_time_format.dart';
import 'package:pos_flutter/utils/order_number.dart';
import 'package:pos_flutter/widgets/status_chip.dart';

/// The Sales history table (Sales history.png):
///
/// ```
/// | Order  Time      Items  Payment  Discount        Total   Status   |
/// | #0024  10:43 AM  4      [Cash]   Senior        ₱500.00   [Paid]   |
/// | #0022  10:18 AM  1      [Cash]   —            ~₱140.00~  [Voided] |
/// ```
///
/// [SalesTableHeader] is the grey heading row and [SalesTableRow] one sale.
/// Both lay out their cells with [_columns], so the columns always line up.

/// Column widths, measured from the design at 1280×800. Discount takes
/// whatever room is left.
const double _orderWidth = 88;
const double _timeWidth = 100;
const double _itemsWidth = 64;
const double _paymentWidth = 104;
const double _totalWidth = 112;
const double _statusWidth = 104;

/// One row of cells, in column order.
Widget _columns({
  required Widget order,
  required Widget time,
  required Widget items,
  required Widget payment,
  required Widget discount,
  required Widget total,
  required Widget status,
}) {
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
    child: Row(
      children: [
        SizedBox(width: _orderWidth, child: order),
        SizedBox(width: _timeWidth, child: time),
        SizedBox(width: _itemsWidth, child: items),
        SizedBox(width: _paymentWidth, child: payment),
        Expanded(child: discount),
        SizedBox(width: _totalWidth, child: total),
        const SizedBox(width: AppSpacing.s24),
        SizedBox(width: _statusWidth, child: status),
      ],
    ),
  );
}

/// The heading row: "Order  Time  Items ...".
class SalesTableHeader extends StatelessWidget {
  const SalesTableHeader({super.key});

  @override
  Widget build(BuildContext context) {
    Text heading(String text, {TextAlign align = TextAlign.start}) =>
        Text(text, style: AppTextStyles.tableHeader, textAlign: align);

    return Container(
      height: AppSizes.tableHeaderHeight,
      decoration: const BoxDecoration(
        color: AppColors.panel,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: _columns(
        order: heading('Order'),
        time: heading('Time'),
        items: heading('Items'),
        payment: heading('Payment'),
        discount: heading('Discount'),
        total: heading('Total', align: TextAlign.end),
        status: heading('Status'),
      ),
    );
  }
}

/// One sale in the table. Tapping it calls [onTap]; the selected row is
/// highlighted.
class SalesTableRow extends StatelessWidget {
  final SaleListEntry entry;
  final bool isSelected;
  final VoidCallback onTap;

  const SalesTableRow({
    super.key,
    required this.entry,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cell = AppTextStyles.tableCell;
    final isVoided = entry.status == SaleStatus.voided;

    // Flutter note: Material + InkWell gives the ripple on tap; the
    // Material's color is the row background.
    return Material(
      color: isSelected ? AppColors.accentSoft : AppColors.surface,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: AppSizes.tableRowHeight,
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.border)),
          ),
          child: _columns(
            order: Text(
              formatOrderNumber(entry.id),
              style: AppTextStyles.item.tabular,
            ),
            time: Text(formatTime(entry.createdAt), style: cell.tabular),
            items: Text('${entry.itemCount}', style: cell.tabular),
            payment: Align(
              alignment: Alignment.centerLeft,
              child: _paymentChip(entry.paymentMethod),
            ),
            discount: Text(
              _discountLabel(entry.discountType),
              style: cell.copyWith(color: AppColors.text2),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            // A voided sale never happened, so its total is struck through
            // (and greyed). A refunded sale did happen, so it isn't.
            total: Text(
              formatPeso(entry.total),
              textAlign: TextAlign.end,
              style: isVoided
                  ? AppTextStyles.item.tabular.copyWith(
                      color: AppColors.muted,
                      decoration: TextDecoration.lineThrough,
                    )
                  : AppTextStyles.item.tabular,
            ),
            status: Align(
              alignment: Alignment.centerLeft,
              child: StatusChip(type: _statusChip(entry.status)),
            ),
          ),
        ),
      ),
    );
  }

  /// Old sales from before payments were recorded have no method: "—".
  static Widget _paymentChip(PaymentMethod? method) {
    return switch (method) {
      PaymentMethod.cash => const StatusChip(type: StatusChipType.cash),
      PaymentMethod.gcash => const StatusChip(type: StatusChipType.gcash),
      null => Text('—', style: AppTextStyles.tableCell),
    };
  }

  /// The short form used in the table ("Senior", as in the design).
  static String _discountLabel(DiscountType? type) {
    return switch (type) {
      DiscountType.seniorCitizen => 'Senior',
      DiscountType.pwd => 'PWD',
      null => '—',
    };
  }

  static StatusChipType _statusChip(SaleStatus status) {
    return switch (status) {
      SaleStatus.paid => StatusChipType.paid,
      SaleStatus.voided => StatusChipType.voided,
      SaleStatus.refunded => StatusChipType.refunded,
    };
  }
}
