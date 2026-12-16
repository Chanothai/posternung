import 'package:posternung/core/catalog/order_status.dart';
import 'package:posternung/features/orders/domain/entities/order_payment_status.dart';
import 'package:posternung/features/orders/domain/entities/order_summary.dart';

/// An `OrderSummary` with every field set; override only what a test is
/// about. Defaults describe an ordinary, not-overdue `AWAITING_PAYMENT`
/// order with no image.
OrderSummary orderSummaryFixture({
  String id = '11111111-1111-1111-1111-111111111111',
  String orderNo = 'PN-261216-0001',
  OrderStatus? status = OrderStatus.awaitingPayment,
  String totalAmount = '1250.00',
  String itemTitle = 'Blade Runner',
  String? itemThumbnailUrl,
  DateTime? createdAt,
  bool isPaymentOverdue = false,
  OrderPaymentStatus? paymentStatus,
  String? cancellationReason,
  String? carrier,
  String? trackingNo,
}) => OrderSummary(
  id: id,
  orderNo: orderNo,
  posterId: '22222222-2222-2222-2222-222222222222',
  status: status,
  totalAmount: totalAmount,
  itemTitle: itemTitle,
  itemThumbnailUrl: itemThumbnailUrl,
  createdAt: createdAt ?? DateTime(2026, 12, 16, 10),
  paymentDueAt: null,
  isPaymentOverdue: isPaymentOverdue,
  paymentStatus: paymentStatus,
  cancellationReason: cancellationReason,
  carrier: carrier,
  trackingNo: trackingNo,
  shippedAt: null,
);

/// A full `OrderListItem` as the backend sends it. Keys are exactly the
/// contract's 15 (`OrderListItem.required`).
Map<String, dynamic> orderListItemJson({
  String status = 'AWAITING_PAYMENT',
  String? paymentStatus,
}) => {
  'id': '11111111-1111-1111-1111-111111111111',
  'order_no': 'PN-261216-0001',
  'poster_id': '22222222-2222-2222-2222-222222222222',
  'status': status,
  'total_amount': '1250.00',
  'item_title': 'Blade Runner',
  'item_thumbnail_url': 'https://cdn.example/p.jpg',
  'created_at': '2026-12-16T10:00:00Z',
  'payment_due_at': '2026-12-16T11:00:00Z',
  'is_payment_overdue': false,
  'payment_status': paymentStatus,
  'cancellation_reason': null,
  'carrier': null,
  'tracking_no': null,
  'shipped_at': null,
};
