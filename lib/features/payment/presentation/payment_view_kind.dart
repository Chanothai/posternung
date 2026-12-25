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
      _ => PaymentViewKind.other,
    };
