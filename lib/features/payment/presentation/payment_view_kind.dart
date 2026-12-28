import '../../../core/catalog/order_payment_status.dart';
import '../../../core/catalog/order_status.dart';
import '../domain/entities/order_payment.dart';

/// Which face the payment page shows for an answer — decided from the
/// server's fields alone.
enum PaymentViewKind {
  /// `AWAITING_PAYMENT`, not overdue, account present: the buyer can pay.
  pending,

  /// `AWAITING_PAYMENT` and the **server** says overdue.
  overdue,

  /// `AWAITING_PAYMENT`, not overdue, but no account to show
  /// (`bank_transfer: null`) — the page cannot say where to pay.
  notReady,

  /// `PAYMENT_REVIEW`.
  review,

  /// `CANCELLED` **and** the payment says `REJECTED` — the shop looked at
  /// the claim and said no (`ADR-0035` A7-D2). A `CANCELLED` with any other
  /// payment state is [other]: it must not tell the buyer their payment was
  /// refused (A7 Alternatives #3).
  rejected,

  /// Every other status, and a status this build does not know.
  other,
}

/// 🔴 [OrderPayment.isPaymentOverdue] is the only timeout signal; the
/// countdown's value never enters here (SCR-08 AC-5, `security-baseline` §4).
/// A stray `true` on a non-`AWAITING_PAYMENT` order repaints nothing — same
/// rule as `orderDisplayStatusOf`.
PaymentViewKind paymentViewKindOf(OrderPayment payment) =>
    switch (payment.status) {
      OrderStatus.awaitingPayment =>
        payment.isPaymentOverdue
            ? PaymentViewKind.overdue
            : payment.bankTransfer == null
            ? PaymentViewKind.notReady
            : PaymentViewKind.pending,
      OrderStatus.paymentReview => PaymentViewKind.review,
      OrderStatus.cancelled =>
        payment.paymentStatus == OrderPaymentStatus.rejected
            ? PaymentViewKind.rejected
            : PaymentViewKind.other,
      _ => PaymentViewKind.other,
    };

/// 🔴 Where "ฉันโอนแล้ว" exists: a payable order, and one the server says is
/// overdue — a buyer who transferred in time but pressed late must still be
/// able to say so (`ADR-0035` A12-D3). Nowhere else: not on an unconfigured
/// shop, not while under review, not once rejected (`BR-P10`), not on any
/// other status. Closed on purpose — a new kind has no button until it is
/// added here.
bool paymentCanClaim(PaymentViewKind kind) => switch (kind) {
  PaymentViewKind.pending || PaymentViewKind.overdue => true,
  PaymentViewKind.notReady ||
  PaymentViewKind.review ||
  PaymentViewKind.rejected ||
  PaymentViewKind.other => false,
};
