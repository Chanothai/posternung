import 'package:flutter_test/flutter_test.dart';
import 'package:posternung/core/catalog/order_status.dart';
import 'package:posternung/features/payment/presentation/payment_view_kind.dart';

import '../../../support/payment_fixtures.dart';

void main() {
  PaymentViewKind kind({
    OrderStatus? status = OrderStatus.awaitingPayment,
    bool overdue = false,
    bool hasBank = true,
  }) => paymentViewKindOf(
    orderPaymentFixture(
      status: status,
      isPaymentOverdue: overdue,
      bankTransfer: hasBank ? bankSetA : null,
    ),
  );

  test('payable: awaiting, not overdue, account present', () {
    expect(kind(), PaymentViewKind.pending);
  });

  test(
    'overdue is the server flag and wins over the account being present',
    () {
      expect(kind(overdue: true), PaymentViewKind.overdue);
      expect(kind(overdue: true, hasBank: false), PaymentViewKind.overdue);
    },
  );

  test('awaiting, not overdue, no account -> notReady (not "pending" with '
      'nothing to show)', () {
    expect(kind(hasBank: false), PaymentViewKind.notReady);
  });

  test('PAYMENT_REVIEW is review whatever else the answer says', () {
    expect(kind(status: OrderStatus.paymentReview), PaymentViewKind.review);
    expect(
      kind(status: OrderStatus.paymentReview, overdue: true),
      PaymentViewKind.review,
    );
  });

  test('every other status, and an unknown one, is "other" — even with a '
      'stray overdue flag or a stray account', () {
    for (final status in [
      OrderStatus.awaitingShipment,
      OrderStatus.shipped,
      OrderStatus.completed,
      OrderStatus.cancelled,
      OrderStatus.disputed,
      OrderStatus.refunded,
      null,
    ]) {
      expect(kind(status: status), PaymentViewKind.other, reason: '$status');
      expect(
        kind(status: status, overdue: true, hasBank: false),
        PaymentViewKind.other,
        reason: '$status overdue',
      );
    }
  });
}
