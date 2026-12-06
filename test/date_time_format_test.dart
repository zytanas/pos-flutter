import 'package:flutter_test/flutter_test.dart';

import 'package:pos_flutter/utils/date_time_format.dart';

void main() {
  test('formatTime uses a 12-hour clock with AM/PM', () {
    expect(formatTime(DateTime(2026, 12, 6, 0, 5)), '12:05 AM');
    expect(formatTime(DateTime(2026, 12, 6, 9, 0)), '9:00 AM');
    expect(formatTime(DateTime(2026, 12, 6, 10, 42)), '10:42 AM');
    expect(formatTime(DateTime(2026, 12, 6, 12, 30)), '12:30 PM');
    expect(formatTime(DateTime(2026, 12, 6, 13, 5)), '1:05 PM');
    expect(formatTime(DateTime(2026, 12, 6, 23, 59)), '11:59 PM');
  });
}
