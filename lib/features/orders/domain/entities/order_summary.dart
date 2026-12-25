import '../../../../core/catalog/order_status.dart';
import '../../../../core/catalog/order_payment_status.dart';

/// One row of `GET /orders` — what the buyer's order list needs, and nothing
/// personal (no address, no seller/platform fields: `OrderListItem` carries
/// none).
class OrderSummary {
  const OrderSummary({
    required this.id,
    required this.orderNo,
    required this.posterId,
    required this.status,
    required this.totalAmount,
    required this.itemTitle,
    required this.itemThumbnailUrl,
    required this.createdAt,
    required this.paymentDueAt,
    required this.isPaymentOverdue,
    required this.paymentStatus,
    required this.cancellationReason,
    required this.carrier,
    required this.trackingNo,
    required this.shippedAt,
  });

  final String id;
  final String orderNo;
  final String posterId;

  /// `null` = a status this build doesn't know.
  final OrderStatus? status;

  /// Decimal **string** (`"450.00"`) — never converted to a number.
  final String totalAmount;
  final String itemTitle;
  final String? itemThumbnailUrl;
  final DateTime createdAt;
  final DateTime? paymentDueAt;

  /// Computed by the **server's** clock (`ADR-0035` A7-D3). A display value:
  /// nothing was cancelled or released. Never recompute from the device
  /// clock.
  final bool isPaymentOverdue;
  final OrderPaymentStatus? paymentStatus;

  /// The admin's own text when a payment was rejected — shown verbatim.
  final String? cancellationReason;
  final String? carrier;
  final String? trackingNo;
  final DateTime? shippedAt;
}
