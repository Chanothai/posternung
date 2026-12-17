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

  group('A8-D1 — the closed states have their own display status', () {
    test('COMPLETED / DISPUTED / REFUNDED map to their own value', () {
      expect(_d(OrderStatus.completed), OrderDisplayStatus.completed);
      expect(_d(OrderStatus.disputed), OrderDisplayStatus.disputed);
      expect(_d(OrderStatus.refunded), OrderDisplayStatus.refunded);
    });

    test('unknown status (null) -> other, and it is the only way to get '
        'other', () {
      expect(_d(null), OrderDisplayStatus.other);
      for (final status in OrderStatus.values) {
        for (final payment in <OrderPaymentStatus?>[
          null,
          ...OrderPaymentStatus.values,
        ]) {
          expect(
            _d(status, payment: payment),
            isNot(OrderDisplayStatus.other),
            reason: '$status + $payment',
          );
        }
      }
    });

    test('🔴 CANCELLED with any payment state other than REJECTED is '
        '"cancelled", never "rejected" — including no payment at all', () {
      for (final payment in <OrderPaymentStatus?>[
        null,
        OrderPaymentStatus.awaiting,
        OrderPaymentStatus.claimed,
        OrderPaymentStatus.verified,
      ]) {
        expect(
          _d(OrderStatus.cancelled, payment: payment),
          OrderDisplayStatus.cancelled,
          reason: 'payment=$payment',
        );
      }
    });

    test('🔴 REFUNDED is "refunded" whatever the payment says — REJECTED '
        'included (the money went back; it was not refused)', () {
      for (final payment in <OrderPaymentStatus?>[
        null,
        ...OrderPaymentStatus.values,
      ]) {
        expect(
          _d(OrderStatus.refunded, payment: payment),
          OrderDisplayStatus.refunded,
          reason: 'payment=$payment',
        );
      }
    });

    test('COMPLETED / DISPUTED / SHIPPED ignore the payment status', () {
      for (final payment in <OrderPaymentStatus?>[
        null,
        ...OrderPaymentStatus.values,
      ]) {
        expect(
          _d(OrderStatus.completed, payment: payment),
          OrderDisplayStatus.completed,
        );
        expect(
          _d(OrderStatus.disputed, payment: payment),
          OrderDisplayStatus.disputed,
        );
        expect(
          _d(OrderStatus.shipped, payment: payment),
          OrderDisplayStatus.shipped,
        );
      }
    });

    test('full table: status x payment -> display (one source of truth)', () {
      // Everything except CANCELLED/AWAITING_PAYMENT is independent of the
      // payment column; spell the whole expectation out so a new OrderStatus
      // value fails here instead of falling through silently.
      const byStatus = <OrderStatus, OrderDisplayStatus>{
        OrderStatus.awaitingPayment: OrderDisplayStatus.awaitingPayment,
        OrderStatus.paymentReview: OrderDisplayStatus.paymentReview,
        OrderStatus.awaitingShipment: OrderDisplayStatus.awaitingShipment,
        OrderStatus.shipped: OrderDisplayStatus.shipped,
        OrderStatus.completed: OrderDisplayStatus.completed,
        OrderStatus.disputed: OrderDisplayStatus.disputed,
        OrderStatus.refunded: OrderDisplayStatus.refunded,
      };
      expect(
        byStatus.length + 1,
        OrderStatus.values.length,
        reason: 'every status but CANCELLED is in the table',
      );
      for (final entry in byStatus.entries) {
        for (final payment in <OrderPaymentStatus?>[
          null,
          ...OrderPaymentStatus.values,
        ]) {
          expect(
            _d(entry.key, payment: payment),
            entry.value,
            reason: '${entry.key} + $payment',
          );
        }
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
