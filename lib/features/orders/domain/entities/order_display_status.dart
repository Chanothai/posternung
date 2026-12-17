import '../../../../core/catalog/order_status.dart';
import 'order_payment_status.dart';

/// What the buyer's order list calls an order — the six states of `ADR-0035`
/// D5 as re-read by Amendment 7, the four closed states of Amendment 8
/// (A8-D1), plus one neutral bucket for a status this build doesn't know.
///
/// Not a wire enum: it is derived from three server values, because the
/// wire `OrderStatus` alone can't say "payment rejected" (that is
/// `CANCELLED` + `PaymentStatus.REJECTED`) nor "overdue" (a computed flag).
enum OrderDisplayStatus {
  awaitingPayment,
  paymentOverdue,
  paymentReview,
  awaitingShipment,
  paymentRejected,
  shipped,
  completed,

  /// CANCELLED whose payment was **not** rejected. Says nothing about why.
  cancelled,

  /// REFUNDED — including one whose payment reads REJECTED (A8-D1).
  refunded,
  disputed,

  /// Only a status this build doesn't know. No button, no claim about why.
  other,
}

/// Pure mapping, exhaustive over [OrderStatus] (the analyzer enforces it).
///
/// 🔴 `CANCELLED` is **only** "payment rejected" when the payment says
/// `REJECTED` — a cancelled order with any other payment state (a scheduler
/// or BR-P7 cancel) must not tell the buyer their payment was refused
/// (`ADR-0035` A7 Alternatives #3).
///
/// 🔴 [isPaymentOverdue] only matters on `AWAITING_PAYMENT` — the server
/// sends `false` elsewhere, but a stray `true` must not repaint another
/// state.
OrderDisplayStatus orderDisplayStatusOf({
  required OrderStatus? status,
  required OrderPaymentStatus? paymentStatus,
  required bool isPaymentOverdue,
}) => switch (status) {
  null => OrderDisplayStatus.other,
  OrderStatus.awaitingPayment =>
    isPaymentOverdue
        ? OrderDisplayStatus.paymentOverdue
        : OrderDisplayStatus.awaitingPayment,
  OrderStatus.paymentReview => OrderDisplayStatus.paymentReview,
  OrderStatus.awaitingShipment => OrderDisplayStatus.awaitingShipment,
  OrderStatus.shipped => OrderDisplayStatus.shipped,
  OrderStatus.cancelled =>
    paymentStatus == OrderPaymentStatus.rejected
        ? OrderDisplayStatus.paymentRejected
        : OrderDisplayStatus.cancelled,
  OrderStatus.completed => OrderDisplayStatus.completed,
  OrderStatus.disputed => OrderDisplayStatus.disputed,
  // 🔴 REFUNDED wins over a REJECTED payment: the money went back, which is
  // not "your payment was refused" (A8-D1).
  OrderStatus.refunded => OrderDisplayStatus.refunded,
};
