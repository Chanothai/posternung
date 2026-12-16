import 'package:flutter_test/flutter_test.dart';
import 'package:posternung/core/catalog/order_status.dart';

void main() {
  group('orderStatusFromApi', () {
    const table = <String, OrderStatus>{
      'AWAITING_PAYMENT': OrderStatus.awaitingPayment,
      'PAYMENT_REVIEW': OrderStatus.paymentReview,
      'AWAITING_SHIPMENT': OrderStatus.awaitingShipment,
      'SHIPPED': OrderStatus.shipped,
      'COMPLETED': OrderStatus.completed,
      'CANCELLED': OrderStatus.cancelled,
      'DISPUTED': OrderStatus.disputed,
      'REFUNDED': OrderStatus.refunded,
    };

    for (final entry in table.entries) {
      test('${entry.key} -> ${entry.value}', () {
        expect(orderStatusFromApi(entry.key), entry.value);
      });
    }

    test('the table covers every enum value (no value is unreachable)', () {
      expect(table.values.toSet(), OrderStatus.values.toSet());
      expect(table.length, 8);
    });

    for (final unknown in ['', 'PAID', 'awaiting_payment', 'SHIPPED ']) {
      test('unrecognized "$unknown" -> null, never throws', () {
        expect(orderStatusFromApi(unknown), isNull);
      });
    }
  });
}
