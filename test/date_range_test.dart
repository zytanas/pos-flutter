import 'package:flutter_test/flutter_test.dart';

import 'package:pos_flutter/utils/date_range.dart';
import 'package:pos_flutter/utils/date_time_format.dart';
import 'package:pos_flutter/utils/order_number.dart';

void main() {
  group('DateRange', () {
    test('a day runs from midnight up to (not including) next midnight', () {
      final day = DateRange.day(DateTime(2026, 12, 7, 15, 30));
      expect(day.from, DateTime(2026, 12, 7));
      expect(day.to, DateTime(2026, 12, 8));
      expect(day.contains(DateTime(2026, 12, 7, 23, 59, 59)), isTrue);
      expect(day.contains(DateTime(2026, 12, 8)), isFalse);
      expect(day.contains(DateTime(2026, 12, 6, 23, 59)), isFalse);
      expect(day.isSingleDay, isTrue);
    });

    test('days roll over months and years', () {
      expect(DateRange.day(DateTime(2026, 12, 31)).to, DateTime(2027, 1, 1));
      final picked = DateRange.days(
        DateTime(2026, 11, 28),
        DateTime(2026, 12, 4),
      );
      expect(picked.from, DateTime(2026, 11, 28));
      expect(picked.to, DateTime(2026, 12, 5));
      expect(picked.lastDay, DateTime(2026, 12, 4));
      expect(picked.isSingleDay, isFalse);
    });

    test('a week runs Monday to Sunday', () {
      // Dec 7, 2026 is a Monday; Dec 6 is the Sunday before it.
      final fromMonday = DateRange.week(DateTime(2026, 12, 7, 9));
      expect(fromMonday.from, DateTime(2026, 12, 7));
      expect(fromMonday.to, DateTime(2026, 12, 14));

      final fromSunday = DateRange.week(DateTime(2026, 12, 6, 22));
      expect(fromSunday.from, DateTime(2026, 11, 30));
      expect(fromSunday.to, DateTime(2026, 12, 7));
    });
  });

  test('formatDate and formatDateRange', () {
    expect(formatDate(DateTime(2026, 12, 6, 10, 43)), 'Dec 6, 2026');
    expect(
      formatDateRange(DateRange.day(DateTime(2026, 12, 6))),
      'Dec 6, 2026',
    );
    expect(
      formatDateRange(
        DateRange.days(DateTime(2026, 12, 1), DateTime(2026, 12, 7)),
      ),
      'Dec 1 – 7, 2026',
    );
    expect(
      formatDateRange(
        DateRange.days(DateTime(2026, 11, 28), DateTime(2026, 12, 4)),
      ),
      'Nov 28 – Dec 4, 2026',
    );
    expect(
      formatDateRange(
        DateRange.days(DateTime(2026, 12, 29), DateTime(2027, 1, 4)),
      ),
      'Dec 29, 2026 – Jan 4, 2027',
    );
  });

  test('order numbers: shown as #0024, typed in several ways', () {
    expect(formatOrderNumber(24), '#0024');
    expect(formatOrderNumber(12345), '#12345');

    expect(parseOrderNumber('24'), 24);
    expect(parseOrderNumber('0024'), 24);
    expect(parseOrderNumber('#0024'), 24);
    expect(parseOrderNumber(' # 24 '), 24);
    expect(parseOrderNumber('Juan'), isNull);
    expect(parseOrderNumber('24a'), isNull);
    expect(parseOrderNumber('#'), isNull);
    expect(parseOrderNumber(''), isNull);
  });
}
