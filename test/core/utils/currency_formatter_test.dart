import 'package:flutter_test/flutter_test.dart';
import 'package:posternung/core/utils/currency_formatter.dart';

void main() {
  group('formatThbPrice', () {
    test('formats a plain decimal-as-string price as Baht', () {
      expect(formatThbPrice('450.00'), '฿450.00');
    });

    test('adds thousands separators for large amounts', () {
      expect(formatThbPrice('12500.5'), '฿12,500.50');
    });

    test('zero price', () {
      expect(formatThbPrice('0.00'), '฿0.00');
    });

    test('integer-only string still gets two decimal places', () {
      expect(formatThbPrice('620'), '฿620.00');
    });

    test('null price falls back rather than crashing', () {
      expect(formatThbPrice(null), '฿-');
    });

    test('empty string falls back rather than crashing', () {
      expect(formatThbPrice(''), '฿-');
    });

    test('malformed price falls back rather than crashing', () {
      expect(formatThbPrice('not-a-number'), '฿-');
    });

    test('custom fallback is honored', () {
      expect(formatThbPrice(null, fallback: 'N/A'), 'N/A');
    });
  });

  group('formatThbDecimal (string-only, never via double)', () {
    test('same output as formatThbPrice for ordinary amounts', () {
      for (final v in ['450.00', '12500.5', '0.00', '620', '1250.00']) {
        expect(formatThbDecimal(v), formatThbPrice(v), reason: v);
      }
    });

    test('a value a double cannot hold keeps every digit', () {
      expect(
        formatThbDecimal('9007199254740993.10'),
        '฿9,007,199,254,740,993.10',
      );
      // Mutation witness: the num-based formatter loses the last digits.
      expect(
        formatThbPrice('9007199254740993.10'),
        isNot('฿9,007,199,254,740,993.10'),
      );
    });

    test('malformed / null / empty -> fallback, never throws', () {
      for (final v in [null, '', 'abc', '12.3.4', '1e5', ' ']) {
        expect(formatThbDecimal(v), '฿-', reason: '$v');
      }
      expect(formatThbDecimal('x', fallback: '—'), '—');
    });

    test('negative amounts keep the sign after the baht symbol', () {
      expect(formatThbDecimal('-1500.5'), '฿-1,500.50');
    });
  });
}
