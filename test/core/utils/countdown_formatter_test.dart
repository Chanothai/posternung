import 'package:flutter_test/flutter_test.dart';
import 'package:posternung/core/utils/countdown_formatter.dart';

void main() {
  test('mm:ss, zero-padded', () {
    expect(formatCountdownMmSs(const Duration(minutes: 30)), '30:00');
    expect(formatCountdownMmSs(const Duration(seconds: 65)), '01:05');
    expect(formatCountdownMmSs(Duration.zero), '00:00');
  });

  test('a negative span can never print a minus sign', () {
    expect(formatCountdownMmSs(const Duration(seconds: -5)), '00:00');
  });

  test('clamped at 99:59', () {
    expect(formatCountdownMmSs(const Duration(hours: 5)), '99:59');
  });
}
