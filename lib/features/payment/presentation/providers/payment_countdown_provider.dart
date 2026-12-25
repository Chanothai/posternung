import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../payment_view_kind.dart';
import '../state/order_payment_snapshot.dart';
import 'order_payment_view_model.dart';

/// The time left on the payment page, or `null` when there is no honest
/// number to show.
///
/// Same mechanism as `reservationCountdownProvider` (checkout): the span is
/// the **server's** (`payment_due_at - Date header`, `OrderPayment.
/// remainingAtReceipt`) and the anchor is the `Stopwatch` the snapshot was
/// born with — never `DateTime.now()`.
///
/// 🔴 This notifier **displays** and, at zero, **asks the server again**. It
/// never decides the order is overdue: that is `is_payment_overdue` in the
/// next answer, nothing else (SCR-08 AC-3/AC-5). If the reload fails the
/// page keeps its last answer with the clock parked at 00:00 — it does not
/// flip to "timed out" on its own say-so.
///
/// `autoDispose.family`, and the `Timer` dies with the provider
/// (`ref.onDispose`) so nothing ticks for a screen that is gone.
class PaymentCountdownNotifier extends Notifier<Duration?> {
  PaymentCountdownNotifier(this._orderId);

  final String _orderId;

  Timer? _timer;
  Duration _span = Duration.zero;
  Stopwatch? _stopwatch;
  bool _startedPositive = false;

  @override
  Duration? build() {
    ref.onDispose(() => _timer?.cancel());
    _timer?.cancel();
    _timer = null;

    final OrderPaymentSnapshot? snapshot = ref.watch(
      orderPaymentViewModelProvider(_orderId).select((a) => a.value),
    );
    if (snapshot == null) return null;
    if (paymentViewKindOf(snapshot.payment) != PaymentViewKind.pending) {
      return null;
    }
    final Duration? span = snapshot.payment.remainingAtReceipt;
    if (span == null) return null;

    _span = span;
    _stopwatch = snapshot.stopwatch;
    final Duration remaining = _remaining();
    _startedPositive = remaining > Duration.zero;
    if (_startedPositive) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    }
    return remaining;
  }

  Duration _remaining() {
    final Duration remaining = _span - _stopwatch!.elapsed;
    return remaining.isNegative ? Duration.zero : remaining;
  }

  void _tick() {
    final Duration remaining = _remaining();
    state = remaining;
    if (remaining > Duration.zero) return;
    _timer?.cancel();
    _timer = null;
    // Reached zero. Ask; do not conclude. Only when this snapshot started
    // with time on the clock, so an answer that is already at zero (clock
    // skew, a lagging flag) cannot spin a reload loop.
    if (_startedPositive) {
      ref.read(orderPaymentViewModelProvider(_orderId).notifier).refresh();
    }
  }
}

final paymentCountdownProvider = NotifierProvider.autoDispose
    .family<PaymentCountdownNotifier, Duration?, String>(
      PaymentCountdownNotifier.new,
    );
