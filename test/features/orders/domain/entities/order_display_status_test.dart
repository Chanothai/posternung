import 'package:flutter_test/flutter_test.dart';
import 'package:posternung/core/catalog/order_status.dart';
import 'package:posternung/features/orders/domain/entities/order_display_status.dart';
import 'package:posternung/features/orders/domain/entities/order_payment_status.dart';

OrderDisplayStatus _d(
  OrderStatus? status, {
  OrderPaymentStatus? payment,
  bool overdue = false,
}) => orderDisplayStatusOf(
  status: status,
  paymentStatus: payment,
  isPaymentOverdue: overdue,
);

void main() {
  group('orderDisplayStatusOf — the six states of ADR-0035 D5 / A7-D7', () {
    test('AWAITING_PAYMENT, not overdue -> awaitingPayment', () {
      expect(
        _d(OrderStatus.awaitingPayment),
        OrderDisplayStatus.awaitingPayment,
      );
    });

    test('AWAITING_PAYMENT + overdue -> paymentOverdue', () {
      expect(
        _d(OrderStatus.awaitingPayment, overdue: true),
        OrderDisplayStatus.paymentOverdue,
      );
    });

    test('PAYMENT_REVIEW -> paymentReview', () {
      expect(_d(OrderStatus.paymentReview), OrderDisplayStatus.paymentReview);
    });

    test('AWAITING_SHIPMENT -> awaitingShipment', () {
      expect(
        _d(OrderStatus.awaitingShipment),
        OrderDisplayStatus.awaitingShipment,
      );
    });

    test('CANCELLED + payment REJECTED -> paymentRejected', () {
      expect(
        _d(OrderStatus.cancelled, payment: OrderPaymentStatus.rejected),
        OrderDisplayStatus.paymentRejected,
      );
    });

    test('SHIPPED -> shipped', () {
      expect(_d(OrderStatus.shipped), OrderDisplayStatus.shipped);
    });
  });

  group('the neutral bucket', () {
    test('COMPLETED / DISPUTED / REFUNDED -> other', () {
      expect(_d(OrderStatus.completed), OrderDisplayStatus.other);
      expect(_d(OrderStatus.disputed), OrderDisplayStatus.other);
      expect(_d(OrderStatus.refunded), OrderDisplayStatus.other);
    });

    test('unknown status (null) -> other', () {
      expect(_d(null), OrderDisplayStatus.other);
    });

    test('🔴 CANCELLED with any payment state other than REJECTED is NOT '
        '"rejected" — every one of them, including no payment at all', () {
      for (final payment in <OrderPaymentStatus?>[
        null,
        OrderPaymentStatus.awaiting,
        OrderPaymentStatus.claimed,
        OrderPaymentStatus.verified,
      ]) {
        expect(
          _d(OrderStatus.cancelled, payment: payment),
          OrderDisplayStatus.other,
          reason: 'payment=$payment',
        );
      }
    });
  });

  group('overdue only ever applies to AWAITING_PAYMENT', () {
    for (final status in OrderStatus.values) {
      if (status == OrderStatus.awaitingPayment) continue;
      test('overdue=true does not change $status', () {
        expect(_d(status, overdue: true), _d(status, overdue: false));
      });
    }

    test('overdue=true does not turn a rejected cancellation into overdue', () {
      expect(
        _d(
          OrderStatus.cancelled,
          payment: OrderPaymentStatus.rejected,
          overdue: true,
        ),
        OrderDisplayStatus.paymentRejected,
      );
    });
  });

  test('payment status on a non-cancelled order never produces "rejected"', () {
    for (final status in OrderStatus.values) {
      if (status == OrderStatus.cancelled) continue;
      expect(
        _d(status, payment: OrderPaymentStatus.rejected),
        isNot(OrderDisplayStatus.paymentRejected),
        reason: '$status',
      );
    }
  });

  group('orderPaymentStatusFromApi', () {
    test('four known values, null and unknown -> null', () {
      expect(
        orderPaymentStatusFromApi('AWAITING'),
        OrderPaymentStatus.awaiting,
      );
      expect(orderPaymentStatusFromApi('CLAIMED'), OrderPaymentStatus.claimed);
      expect(
        orderPaymentStatusFromApi('VERIFIED'),
        OrderPaymentStatus.verified,
      );
      expect(
        orderPaymentStatusFromApi('REJECTED'),
        OrderPaymentStatus.rejected,
      );
      expect(orderPaymentStatusFromApi(null), isNull);
      expect(orderPaymentStatusFromApi('REFUNDED'), isNull);
    });
  });
}
