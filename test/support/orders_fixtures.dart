import 'package:posternung/core/catalog/order_status.dart';
import 'package:posternung/features/orders/domain/entities/order_payment_status.dart';
import 'package:posternung/features/orders/domain/entities/order_summary.dart';

/// An `OrderSummary` with every field set; override only what a test is
/// about. Defaults describe an ordinary, not-overdue `AWAITING_PAYMENT`
/// order with no image.
///
/// 🔴 [paymentDueAt] and [isPaymentOverdue] are two independent inputs on
/// purpose: the app must read only the flag (A7-D3). A test about that rule
/// sets them to *contradict* each other with dates far from any real "now"
/// ([farPast] / [farFuture]) so the verdict cannot depend on when it runs.
/// Dates so far from any run time that comparing them with the device clock
/// gives the same answer in every year this suite will ever run.
final DateTime farPast = DateTime.utc(2001);
final DateTime farFuture = DateTime.utc(2099);

OrderSummary orderSummaryFixture({
  String id = '11111111-1111-1111-1111-111111111111',
  String orderNo = 'PN-261216-0001',
  OrderStatus? status = OrderStatus.awaitingPayment,
  String totalAmount = '1250.00',
  String itemTitle = 'Blade Runner',
  String? itemThumbnailUrl,
  DateTime? createdAt,
  DateTime? paymentDueAt,
  bool isPaymentOverdue = false,
  OrderPaymentStatus? paymentStatus,
  String? cancellationReason,
  String? carrier,
  String? trackingNo,
  DateTime? shippedAt,
}) => OrderSummary(
  id: id,
  orderNo: orderNo,
  posterId: '22222222-2222-2222-2222-222222222222',
  status: status,
  totalAmount: totalAmount,
  itemTitle: itemTitle,
  itemThumbnailUrl: itemThumbnailUrl,
  createdAt: createdAt ?? DateTime(2026, 12, 16, 10),
  paymentDueAt: paymentDueAt,
  isPaymentOverdue: isPaymentOverdue,
  paymentStatus: paymentStatus,
  cancellationReason: cancellationReason,
  carrier: carrier,
  trackingNo: trackingNo,
  shippedAt: shippedAt,
);

/// A full `OrderListItem` as the backend sends it. Keys are exactly the
/// contract's 15 (`OrderListItem.required`).
Map<String, dynamic> orderListItemJson({
  String status = 'AWAITING_PAYMENT',
  String? paymentStatus,
  String paymentDueAt = '2026-12-16T11:00:00Z',
  bool isPaymentOverdue = false,
}) => {
  'id': '11111111-1111-1111-1111-111111111111',
  'order_no': 'PN-261216-0001',
  'poster_id': '22222222-2222-2222-2222-222222222222',
  'status': status,
  'total_amount': '1250.00',
  'item_title': 'Blade Runner',
  'item_thumbnail_url': 'https://cdn.example/p.jpg',
  'created_at': '2026-12-16T10:00:00Z',
  'payment_due_at': paymentDueAt,
  'is_payment_overdue': isPaymentOverdue,
  'payment_status': paymentStatus,
  'cancellation_reason': null,
  'carrier': null,
  'tracking_no': null,
  'shipped_at': null,
};
