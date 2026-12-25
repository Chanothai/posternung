import 'package:flutter_test/flutter_test.dart';
import 'package:posternung/core/catalog/order_payment_status.dart';
import 'package:posternung/core/catalog/order_status.dart';
import 'package:posternung/features/payment/presentation/payment_view_kind.dart';

import '../../../support/payment_fixtures.dart';

void main() {
  PaymentViewKind kind({
    OrderStatus? status = OrderStatus.awaitingPayment,
    bool overdue = false,
    bool hasBank = true,
    OrderPaymentStatus? payment,
  }) => paymentViewKindOf(
    orderPaymentFixture(
      status: status,
      isPaymentOverdue: overdue,
      bankTransfer: hasBank ? bankSetA : null,
      paymentStatus: payment,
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

  test('CANCELLED is "rejected" only when the PAYMENT says REJECTED — any '
      'other payment state (or none) is "other" and must not say rejected', () {
    expect(
      kind(status: OrderStatus.cancelled, payment: OrderPaymentStatus.rejected),
      PaymentViewKind.rejected,
    );
    for (final payment in [
      null,
      OrderPaymentStatus.awaiting,
      OrderPaymentStatus.claimed,
      OrderPaymentStatus.verified,
    ]) {
      expect(
        kind(status: OrderStatus.cancelled, payment: payment),
        PaymentViewKind.other,
        reason: '$payment',
      );
    }
  });

  test('a REJECTED payment on a status that is not CANCELLED repaints '
      'nothing (REFUNDED wins, same as the order list)', () {
    expect(
      kind(status: OrderStatus.refunded, payment: OrderPaymentStatus.rejected),
      PaymentViewKind.other,
    );
    expect(
      kind(
        status: OrderStatus.awaitingPayment,
        payment: OrderPaymentStatus.rejected,
      ),
      PaymentViewKind.pending,
    );
  });

  test('🔴 the claim button exists on exactly two faces — payable and '
      'overdue (A12-D3) — closed over every kind', () {
    final allowed = {
      for (final k in PaymentViewKind.values)
        if (paymentCanClaim(k)) k,
    };
    expect(allowed, {PaymentViewKind.pending, PaymentViewKind.overdue});
  });
}
