import 'package:flutter_test/flutter_test.dart';
import 'package:posternung/core/catalog/order_status.dart';
import 'package:posternung/features/orders/data/models/order_summary_model.dart';
import 'package:posternung/features/orders/data/models/paginated_orders_model.dart';
import 'package:posternung/features/orders/domain/entities/order_payment_status.dart';

import '../../../../support/orders_fixtures.dart';

void main() {
  group('OrderSummaryModel.fromJson', () {
    test('maps every field of OrderListItem (all 15 keys)', () {
      final json =
          orderListItemJson(status: 'SHIPPED', paymentStatus: 'VERIFIED')
            ..['cancellation_reason'] = 'x'
            ..['carrier'] = 'Kerry'
            ..['tracking_no'] = 'KE123'
            ..['shipped_at'] = '2026-12-17T09:00:00Z'
            ..['is_payment_overdue'] = true;
      expect(json.length, 15);

      final e = OrderSummaryModel.fromJson(json).toEntity();

      expect(e.id, '11111111-1111-1111-1111-111111111111');
      expect(e.orderNo, 'PN-261216-0001');
      expect(e.posterId, '22222222-2222-2222-2222-222222222222');
      expect(e.status, OrderStatus.shipped);
      expect(e.totalAmount, '1250.00');
      expect(e.itemTitle, 'Blade Runner');
      expect(e.itemThumbnailUrl, 'https://cdn.example/p.jpg');
      expect(e.createdAt, DateTime.utc(2026, 12, 16, 10));
      expect(e.paymentDueAt, DateTime.utc(2026, 12, 16, 11));
      expect(e.isPaymentOverdue, isTrue);
      expect(e.paymentStatus, OrderPaymentStatus.verified);
      expect(e.cancellationReason, 'x');
      expect(e.carrier, 'Kerry');
      expect(e.trackingNo, 'KE123');
      expect(e.shippedAt, DateTime.utc(2026, 12, 17, 9));
    });

    // `is_payment_overdue` is the server's verdict (A7-D3). The mapper must
    // carry it through untouched whatever `payment_due_at` says — dates 25
    // years either side of any run time, so the clock can't decide it.
    test('due date long past but the flag false -> NOT overdue', () {
      final e = OrderSummaryModel.fromJson(
        orderListItemJson(
          paymentDueAt: '2001-01-01T00:00:00Z',
          isPaymentOverdue: false,
        ),
      ).toEntity();
      expect(e.paymentDueAt, DateTime.utc(2001));
      expect(e.isPaymentOverdue, isFalse);
    });

    test('due date far in the future but the flag true -> overdue', () {
      final e = OrderSummaryModel.fromJson(
        orderListItemJson(
          paymentDueAt: '2099-01-01T00:00:00Z',
          isPaymentOverdue: true,
        ),
      ).toEntity();
      expect(e.paymentDueAt, DateTime.utc(2099));
      expect(e.isPaymentOverdue, isTrue);
    });

    test('total_amount stays the decimal string — no number round trip', () {
      final json = orderListItemJson()
        ..['total_amount'] = '9007199254740993.10';
      final e = OrderSummaryModel.fromJson(json).toEntity();
      expect(e.totalAmount, '9007199254740993.10');
    });

    test('every nullable field may be null (key present with null)', () {
      final json = orderListItemJson()
        ..['item_thumbnail_url'] = null
        ..['payment_due_at'] = null
        ..['payment_status'] = null
        ..['cancellation_reason'] = null
        ..['carrier'] = null
        ..['tracking_no'] = null
        ..['shipped_at'] = null;

      final e = OrderSummaryModel.fromJson(json).toEntity();

      expect(e.itemThumbnailUrl, isNull);
      expect(e.paymentDueAt, isNull);
      expect(e.paymentStatus, isNull);
      expect(e.cancellationReason, isNull);
      expect(e.carrier, isNull);
      expect(e.trackingNo, isNull);
      expect(e.shippedAt, isNull);
    });

    test('every nullable field may be absent from the JSON', () {
      final json = orderListItemJson()
        ..removeWhere(
          (k, _) => const {
            'item_thumbnail_url',
            'payment_due_at',
            'payment_status',
            'cancellation_reason',
            'carrier',
            'tracking_no',
            'shipped_at',
          }.contains(k),
        );
      expect(
        () => OrderSummaryModel.fromJson(json).toEntity(),
        returnsNormally,
      );
    });

    test('unknown status and unknown payment_status do not throw', () {
      final json = orderListItemJson(
        status: 'SOMETHING_NEW',
        paymentStatus: 'SOMETHING_ELSE',
      );
      final e = OrderSummaryModel.fromJson(json).toEntity();
      expect(e.status, isNull);
      expect(e.paymentStatus, isNull);
    });

    test('all eight known statuses map to a non-null status', () {
      for (final s in const [
        'AWAITING_PAYMENT',
        'PAYMENT_REVIEW',
        'AWAITING_SHIPMENT',
        'SHIPPED',
        'COMPLETED',
        'CANCELLED',
        'DISPUTED',
        'REFUNDED',
      ]) {
        expect(
          OrderSummaryModel.fromJson(
            orderListItemJson(status: s),
          ).toEntity().status,
          isNotNull,
          reason: s,
        );
      }
    });
  });

  test('PaginatedOrdersModel maps items, total, limit, offset', () {
    final page = PaginatedOrdersModel.fromJson({
      'items': [orderListItemJson(), orderListItemJson(status: 'SHIPPED')],
      'total': 130,
      'limit': 100,
      'offset': 0,
    }).toEntity();

    expect(page.items.length, 2);
    expect(page.items[1].status, OrderStatus.shipped);
    expect(page.total, 130);
    expect(page.limit, 100);
    expect(page.offset, 0);
    expect(page.isTruncated, isTrue);
  });

  test('isTruncated is false when total == items.length (and when empty)', () {
    final full = PaginatedOrdersModel.fromJson({
      'items': [orderListItemJson()],
      'total': 1,
      'limit': 100,
      'offset': 0,
    }).toEntity();
    final empty = PaginatedOrdersModel.fromJson({
      'items': <Object>[],
      'total': 0,
      'limit': 100,
      'offset': 0,
    }).toEntity();
    expect(full.isTruncated, isFalse);
    expect(empty.isTruncated, isFalse);
  });
}
