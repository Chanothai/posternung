import 'package:flutter_test/flutter_test.dart';

import '../../../../support/payment_fixtures.dart';

void main() {
  group('OrderPayment.remainingAtReceipt — server clock only', () {
    test('is payment_due_at minus the server\'s own "now"', () {
      expect(
        orderPaymentFixture().remainingAtReceipt,
        const Duration(minutes: 30),
      );
    });

    test('null without the server clock — never falls back to the device', () {
      expect(orderPaymentFixture(noServerNow: true).remainingAtReceipt, isNull);
    });

    test('null without a due time', () {
      expect(orderPaymentFixture(noDueAt: true).remainingAtReceipt, isNull);
    });

    test('the device clock changes nothing: dates decades from today give '
        'the same span', () {
      final far = orderPaymentFixture(
        serverReceivedAt: DateTime.utc(2099, 1, 1, 8),
        paymentDueAt: DateTime.utc(2099, 1, 1, 8, 45),
      );
      expect(far.remainingAtReceipt, const Duration(minutes: 45));
    });

    test('a due time already behind the server clock is negative, not clamped '
        'here (the countdown clamps for display)', () {
      final late = orderPaymentFixture(
        serverReceivedAt: DateTime.utc(2026, 12, 25, 13, 5),
      );
      expect(late.remainingAtReceipt, const Duration(minutes: -5));
    });
  });
}
