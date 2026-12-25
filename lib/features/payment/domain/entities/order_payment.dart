import '../../../../core/catalog/order_payment_status.dart';
import '../../../../core/catalog/order_status.dart';
import 'bank_transfer_details.dart';

/// What the payment page needs about one order
/// (`GET /orders/{order_id}/payment` → `OrderPaymentResponse`).
///
/// 🔴 [isPaymentOverdue] is the server's verdict and the **only** thing that
/// says "timed out" (`ADR-0035` A7-D3/A12-D6) — [paymentDueAt] is carried for
/// the countdown's arithmetic and nothing else, and nothing in this class
/// reads the device clock.
class OrderPayment {
  const OrderPayment({
    required this.orderId,
    required this.orderNo,
    required this.status,
    required this.totalAmount,
    required this.paymentDueAt,
    required this.isPaymentOverdue,
    required this.paymentStatus,
    required this.cancellationReason,
    required this.bankTransfer,
    required this.serverReceivedAt,
  });

  final String orderId;
  final String orderNo;

  /// `null` = a status this build doesn't know.
  final OrderStatus? status;

  /// Decimal **string** (`"1250.00"`), exactly as sent — never converted to
  /// a number, so what is shown and what is copied cannot differ by a float.
  final String totalAmount;
  final DateTime? paymentDueAt;
  final bool isPaymentOverdue;

  /// Status of the order's latest payment row. `null` = never claimed, or a
  /// value this build does not know (`ADR-0035` A12-D4).
  final OrderPaymentStatus? paymentStatus;

  /// Why the order was cancelled, in the shop's own words — shown to the
  /// buyer **exactly as sent** when the payment was rejected (A7-D2).
  final String? cancellationReason;

  /// `null` = the server is not showing an account for this order (every
  /// status but a not-yet-overdue `AWAITING_PAYMENT` — `ADR-0035` A11-D4 —
  /// or a future payment method that has no bank account).
  final BankTransferDetails? bankTransfer;

  /// The server's own clock when it answered (the `Date` header); `null`
  /// when absent or malformed.
  final DateTime? serverReceivedAt;

  /// How long was left until [paymentDueAt] **at the moment the response was
  /// received**, by the server's two clocks — the span the countdown counts
  /// down from, anchored on a `Stopwatch` started at that same moment.
  ///
  /// 🔴 `null` when either end is unknown. There is deliberately no fallback
  /// to `DateTime.now()` (`security-baseline` §4): a screen that cannot say
  /// how long is left says nothing rather than something the device made up.
  Duration? get remainingAtReceipt {
    final due = paymentDueAt;
    final now = serverReceivedAt;
    if (due == null || now == null) return null;
    return due.difference(now);
  }
}
