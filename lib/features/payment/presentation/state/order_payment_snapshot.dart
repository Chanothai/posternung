import '../../domain/entities/order_payment.dart';

/// One answer from `GET /orders/{order_id}/payment`, paired with the
/// `Stopwatch` started the moment it arrived.
///
/// The pairing is the point: the countdown is
/// `payment.remainingAtReceipt - stopwatch.elapsed`, so the span (server
/// clock) and the anchor (a monotonic stopwatch, immune to the buyer changing
/// the device clock) must be born together. A reload builds a new snapshot
/// and therefore a new anchor — which is how "resumed → re-anchor the clock"
/// (SCR-08 AC-3) falls out of "resumed → reload".
class OrderPaymentSnapshot {
  const OrderPaymentSnapshot({required this.payment, required this.stopwatch});

  final OrderPayment payment;
  final Stopwatch stopwatch;
}
