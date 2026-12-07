import 'package:pos_flutter/models/app_settings.dart';
import 'package:pos_flutter/models/payment.dart';
import 'package:pos_flutter/models/receipt.dart';
import 'package:pos_flutter/models/sale.dart';
import 'package:pos_flutter/utils/checkout_math.dart';
import 'package:pos_flutter/utils/currency.dart';
import 'package:pos_flutter/utils/date_time_format.dart';

/// Characters per line on a 58mm thermal printer (with the standard font).
const int receipt58mmWidth = 32;

/// The receipt of a saved [sale] as text, laid out with the owner's
/// [settings]: store details, footer and paper width. Every receipt
/// preview uses this, and the printer will get the same text in phase 7.
String formatReceipt(Sale sale, AppSettings settings) {
  final formatter = ReceiptFormatter(
    width: settings.receipt.paperWidth.columns,
  );
  return formatter.format(Receipt.fromSale(sale, settings: settings));
}

/// Lays out a [Receipt] as plain text lines for a thermal printer:
///
/// ```
///         Your Store Name
///  123 Sample St., Brgy. Sample,
///               City
///          0900 000 0000
///       TIN 123-456-789-000
///
///            ORDER SLIP
/// --------------------------------
/// Order No.                     12
/// Date       Dec 06, 2026 02:35 PM
/// Cashier                      Ana
/// --------------------------------
/// Café Latte (Large)
///   + Oat milk
///   2 x 195.00              390.00
/// --------------------------------
/// Subtotal                  390.00
/// ================================
/// TOTAL                     390.00
/// ================================
/// Payment                     Cash
/// Cash received             500.00
/// Change                    110.00
/// --------------------------------
///  THIS IS AN ORDER SLIP, NOT AN
///         OFFICIAL RECEIPT
///
///            Thank you!
/// ```
///
/// Empty address, contact and TIN lines are left out: the TIN is optional,
/// and the owner can hide the address and contact in Settings → Receipt.
///
/// With a Senior Citizen/PWD discount, these lines go under the subtotal:
///
/// ```
/// Senior Citizen Disc.      -56.00
///   Name: Lola Remedios
///   ID No.: SC-12345
/// ```
///
/// At a VAT-registered store the VAT removed gets its own line first, and
/// the discount line shows only the 20%:
///
/// ```
/// Less VAT 12%              -36.96
/// Senior Citizen Disc.      -61.61
/// ```
///
/// "THIS IS AN ORDER SLIP, NOT AN OFFICIAL RECEIPT" always prints: there is
/// no setting to turn it off, because these slips are not BIR receipts.
/// The owner's footer message comes after it.
///
/// For GCash, "Cash received" and "Change" are replaced by the reference
/// number, if the cashier entered one: `GCash Ref. No.        1029384756`.
///
/// The on-screen preview shows exactly these lines, and phase 4 sends the
/// same lines to the printer, so what the cashier previews is what prints.
///
/// No line is ever longer than [width]. Long text wraps onto the next line,
/// and amounts are never cut off.
///
/// Note: line lengths are counted in characters. That's right for letters,
/// digits and accented letters like "é", but not for emoji, which thermal
/// printers can't print anyway.
class ReceiptFormatter {
  /// Characters per line. 32 for 58mm paper; 80mm printers use 48.
  final int width;

  const ReceiptFormatter({this.width = receipt58mmWidth});

  /// The receipt as one string, with a newline after each line except the
  /// last.
  String format(Receipt receipt) => formatLines(receipt).join('\n');

  /// The receipt as a list of lines, none longer than [width].
  List<String> formatLines(Receipt receipt) {
    // Dart note: `<String>[]` is an empty list that can only hold Strings.
    // `addAll` adds every item of another list, like JS `push(...items)`.
    final lines = <String>[];

    // ----- Header: store details -----
    lines.addAll(_centered(receipt.storeName));
    lines.addAll(_centered(receipt.storeAddress));
    lines.addAll(_centered(receipt.storeContact));
    if (receipt.storeTin.isNotEmpty) {
      lines.addAll(_centered('TIN ${receipt.storeTin}'));
    }
    lines.add('');
    lines.addAll(_centered('ORDER SLIP'));
    lines.add(_divider('-'));

    // ----- Order number and date -----
    lines.addAll(_leftRight('Order No.', '${receipt.orderNumber}'));
    lines.addAll(_leftRight('Date', formatReceiptDateTime(receipt.dateTime)));
    if (receipt.cashierName case final cashier?) {
      lines.addAll(_leftRight('Cashier', cashier));
    }
    lines.add(_divider('-'));

    // ----- Items -----
    // The name (and size) gets its own line(s) so long names can use the
    // full width, then one line per add-on, then "qty x price" with the
    // line total on the right. The price of one already includes the
    // add-ons, so the add-on lines show no amount.
    for (final item in receipt.items) {
      final size = item.sizeName;
      lines.addAll(
        wrapText(size == null ? item.name : '${item.name} ($size)', width),
      );
      for (final addOn in item.addOns) {
        lines.addAll(_indented('+ ${addOn.name}'));
      }
      lines.addAll(
        _leftRight(
          '  ${item.quantity} x ${formatAmount(item.unitPrice)}',
          formatAmount(item.lineTotal),
        ),
      );
    }
    lines.add(_divider('-'));

    // ----- Totals -----
    lines.addAll(_leftRight('Subtotal', formatAmount(receipt.subtotal)));

    final discount = receipt.discount;
    if (discount != null) {
      if (discount.vatExempt > 0) {
        lines.addAll(
          _leftRight(
            'Less VAT $vatPercent%',
            formatAmount(-discount.vatExempt),
          ),
        );
      }
      lines.addAll(
        _leftRight(
          '${discount.type.label} Disc.',
          formatAmount(-discount.percentAmount),
        ),
      );
      lines.addAll(_indented('Name: ${discount.customerName}'));
      lines.addAll(_indented('ID No.: ${discount.idNumber}'));
    }

    lines.add(_divider('='));
    lines.addAll(_leftRight('TOTAL', formatAmount(receipt.total)));
    lines.add(_divider('='));

    // ----- Payment -----
    final payment = receipt.payment;
    if (payment != null) {
      lines.addAll(_leftRight('Payment', payment.method.label));

      // Dart note: `switch` here is a *statement* (it runs code), not the
      // switch *expression* used in payment.dart. Dart still checks that
      // every PaymentMethod is handled.
      switch (payment.method) {
        case PaymentMethod.cash:
          // `?? 0` only matters for a broken record: cash payments always
          // have cashReceived (see Payment.cash).
          lines.addAll(
            _leftRight(
              'Cash received',
              formatAmount(payment.cashReceived ?? 0),
            ),
          );
          lines.addAll(
            _leftRight('Change', formatAmount(payment.changeAmount)),
          );
        case PaymentMethod.gcash:
          final reference = payment.gcashReference;
          if (reference != null) {
            lines.addAll(_leftRight('GCash Ref. No.', reference));
          }
      }
      lines.add(_divider('-'));
    }

    // ----- Footer -----
    // Always printed, whatever the settings: these slips are not official
    // (BIR) receipts. Only the message under it comes from Settings.
    lines.addAll(_centered(Receipt.orderSlipNotice));
    lines.add('');
    lines.addAll(_centered(receipt.footer));

    return lines;
  }

  // ---------- Layout helpers ----------

  /// A full-width line of one character: "--------..." or "========...".
  ///
  /// Dart note: `'-' * 32` repeats a string, like JS `'-'.repeat(32)`.
  String _divider(String character) => character * width;

  /// [text] wrapped and centered. Lines aren't padded on the right, since
  /// trailing spaces print as nothing anyway.
  List<String> _centered(String text) {
    return [
      for (final line in wrapText(text, width))
        ' ' * ((width - line.length) ~/ 2) + line,
    ];
  }

  /// [text] wrapped and indented by 2 spaces (add-ons under an item, and
  /// the name and ID under the discount line).
  List<String> _indented(String text) {
    const indent = '  ';
    return [
      for (final line in wrapText(text, width - indent.length)) '$indent$line',
    ];
  }

  /// [left] at the start of the line and [right] at the end, with spaces in
  /// between: "Subtotal                  345.00".
  ///
  /// If both don't fit on one line, [left] comes first and [right] goes on
  /// the next line, still right-aligned, so a big amount is never cut off.
  List<String> _leftRight(String left, String right) {
    final spaces = width - left.length - right.length;
    if (spaces >= 1) {
      return [left + ' ' * spaces + right];
    }

    return [
      // Keep [left] as it is (with its indent) if it fits on a line.
      if (left.length <= width) left else ...wrapText(left, width),
      for (final line in wrapText(right, width)) line.padLeft(width),
    ];
  }
}

/// Splits [text] into lines of at most [width] characters, breaking
/// between words. A single word longer than a whole line (rare, e.g. a long
/// reference number) is cut into pieces.
///
/// Returns an empty list for empty text, so a blank store contact simply
/// prints no line.
List<String> wrapText(String text, int width) {
  final lines = <String>[];
  var current = '';

  // Split on any run of spaces/tabs/newlines, and skip empty pieces.
  final words = text.split(RegExp(r'\s+')).where((word) => word.isNotEmpty);

  for (final word in words) {
    var rest = word;

    // A word too long for any line: finish the current line, then cut the
    // word into full-width pieces.
    while (rest.length > width) {
      if (current.isNotEmpty) {
        lines.add(current);
        current = '';
      }
      lines.add(rest.substring(0, width));
      rest = rest.substring(width);
    }

    if (rest.isEmpty) {
      continue;
    } else if (current.isEmpty) {
      current = rest;
    } else if (current.length + 1 + rest.length <= width) {
      current = '$current $rest';
    } else {
      lines.add(current);
      current = rest;
    }
  }

  if (current.isNotEmpty) {
    lines.add(current);
  }
  return lines;
}

/// "Dec 06, 2026 02:35 PM": spelled-out month so there's no mix-up between
/// 06/12 and 12/06. Written by hand so we don't need the `intl` package.
String formatReceiptDateTime(DateTime dateTime) {
  String twoDigits(int number) => number.toString().padLeft(2, '0');

  // 0:xx is 12 AM, 12:xx is 12 PM, 13:xx is 1 PM.
  final hour12 = dateTime.hour % 12 == 0 ? 12 : dateTime.hour % 12;
  final amPm = dateTime.hour < 12 ? 'AM' : 'PM';

  // `month` is 1–12, list positions are 0–11, hence the `- 1`.
  return '${monthNames[dateTime.month - 1]} ${twoDigits(dateTime.day)}, '
      '${dateTime.year} ${twoDigits(hour12)}:${twoDigits(dateTime.minute)} '
      '$amPm';
}
