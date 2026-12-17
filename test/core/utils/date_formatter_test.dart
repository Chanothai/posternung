import 'package:flutter_test/flutter_test.dart';
import 'package:posternung/core/utils/date_formatter.dart';

void main() {
  // Local-zone constructors: the expectation holds in any zone the suite
  // runs in, because the formatter reads the local fields back.
  group('formatThaiDate — A8-D4 `17 ธ.ค. 2569`', () {
    test('the owner\'s example', () {
      expect(formatThaiDate(DateTime(2026, 12, 17, 16, 11)), '17 ธ.ค. 2569');
    });

    test('all twelve months, in order, with the right abbreviation', () {
      const expected = [
        'ม.ค.',
        'ก.พ.',
        'มี.ค.',
        'เม.ย.',
        'พ.ค.',
        'มิ.ย.',
        'ก.ค.',
        'ส.ค.',
        'ก.ย.',
        'ต.ค.',
        'พ.ย.',
        'ธ.ค.',
      ];
      for (var m = 1; m <= 12; m++) {
        expect(
          formatThaiDate(DateTime(2026, m, 5)),
          '5 ${expected[m - 1]} 2569',
          reason: 'month $m',
        );
      }
    });

    test('Buddhist year = Gregorian + 543 (not +544, not unchanged)', () {
      expect(formatThaiDate(DateTime(2000, 6, 1)), '1 มิ.ย. 2543');
      expect(formatThaiDate(DateTime(2026, 1, 1)), '1 ม.ค. 2569');
    });

    test('day is not zero-padded; day comes before month', () {
      // 3 Feb vs 2 Mar: swapping day and month would read "2 ก.พ."
      expect(formatThaiDate(DateTime(2026, 2, 3)), '3 ก.พ. 2569');
      expect(formatThaiDate(DateTime(2026, 3, 2)), '2 มี.ค. 2569');
    });

    test('an instant is shown on the LOCAL calendar day, not the UTC day', () {
      // 20:00Z on 6 March crosses midnight in any zone at or past +04:00.
      final instant = DateTime.utc(2026, 3, 6, 20);
      final shifted = instant.add(instant.toLocal().timeZoneOffset);
      expect(
        formatThaiDate(instant),
        '${shifted.day} มี.ค. ${shifted.year + 543}',
      );
      if (instant.toLocal().timeZoneOffset == const Duration(hours: 7)) {
        // The zone the buyers live in: 7 March, not 6.
        expect(formatThaiDate(instant), '7 มี.ค. 2569');
      }
    });
  });

  group('formatThaiDateTime — `17 ธ.ค. 2569 16:11`, 24-hour', () {
    test('the owner\'s example', () {
      expect(
        formatThaiDateTime(DateTime(2026, 12, 17, 16, 11)),
        '17 ธ.ค. 2569 16:11',
      );
    });

    test('00:xx is 00, not 12 and not 24', () {
      expect(
        formatThaiDateTime(DateTime(2026, 12, 17, 0, 5)),
        '17 ธ.ค. 2569 00:05',
      );
    });

    test('12:xx is 12 (noon), not 00', () {
      expect(
        formatThaiDateTime(DateTime(2026, 12, 17, 12, 30)),
        '17 ธ.ค. 2569 12:30',
      );
    });

    test('13:00 stays 13:00 (no am/pm)', () {
      expect(
        formatThaiDateTime(DateTime(2026, 12, 17, 13)),
        '17 ธ.ค. 2569 13:00',
      );
    });

    test('23:59 stays on the same day', () {
      expect(
        formatThaiDateTime(DateTime(2026, 12, 17, 23, 59)),
        '17 ธ.ค. 2569 23:59',
      );
    });

    test('hour and minute are zero-padded', () {
      expect(
        formatThaiDateTime(DateTime(2026, 1, 9, 7, 3)),
        '9 ม.ค. 2569 07:03',
      );
    });

    test('a UTC instant that crosses midnight in local time moves the date '
        'and the clock together', () {
      final instant = DateTime.utc(2026, 12, 16, 20, 15);
      if (instant.toLocal().timeZoneOffset == const Duration(hours: 7)) {
        expect(formatThaiDateTime(instant), '17 ธ.ค. 2569 03:15');
      } else {
        final local = instant.toLocal();
        expect(formatThaiDateTime(instant), startsWith(formatThaiDate(local)));
      }
    });
  });
}
