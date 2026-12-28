import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../payment_error_display.dart';
import '../payment_view_kind.dart';
import 'order_payment_view_model.dart';

/// What the payment page's clock says right now.
@immutable
class PaymentClock {
  const PaymentClock({this.remaining, this.checking = false});

  /// Time left, or `null` when there is no honest number to show.
  final Duration? remaining;

  /// 🔴 The page can no longer vouch for the account it holds: the clock
  /// reached zero but the server has not (yet) said the order is overdue, or
  /// the last reload failed. The screen hides the account and the amount and
  /// keeps asking — it does not announce a timeout (`ADR-0035` A12-D6).
  final bool checking;

  @override
  bool operator ==(Object other) =>
      other is PaymentClock &&
      other.remaining == remaining &&
      other.checking == checking;

  @override
  int get hashCode => Object.hash(remaining, checking);
}

/// `false` while the app is not in front (paused, hidden, detached, …):
/// nothing asks the server on a screen nobody is looking at. Its own provider
/// so the `WidgetsBindingObserver` is added once and removed with the screen
/// (a notifier's `build` runs again on every answer).
class PaymentAppForegroundNotifier extends Notifier<bool> {
  late final _Observer _observer;

  @override
  bool build() {
    _observer = _Observer((s) => state = s == AppLifecycleState.resumed);
    WidgetsBinding.instance.addObserver(_observer);
    ref.onDispose(() => WidgetsBinding.instance.removeObserver(_observer));
    final now = WidgetsBinding.instance.lifecycleState;
    return now == null || now == AppLifecycleState.resumed;
  }
}

class _Observer with WidgetsBindingObserver {
  _Observer(this._onChange);

  final void Function(AppLifecycleState) _onChange;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _onChange(state);
}

final paymentAppForegroundProvider =
    NotifierProvider.autoDispose<PaymentAppForegroundNotifier, bool>(
      PaymentAppForegroundNotifier.new,
    );

/// How long to wait before asking again while "checking": 5 s, doubling,
/// never more than 30 s (`ADR-0035` A12-D6).
@visibleForTesting
Duration paymentCheckDelay(int attempt) =>
    Duration(seconds: (5 << attempt.clamp(0, 3)).clamp(5, 30).toInt());

/// How often a page with no usable clock (no `Date` header or no
/// `payment_due_at`) asks the server again while the buyer can pay.
const Duration paymentNoClockPollInterval = Duration(seconds: 60);

/// The time left on the payment page, and whether the page is "checking".
///
/// Same mechanism as `reservationCountdownProvider` (checkout): the span is
/// the **server's** (`payment_due_at - Date header`, `OrderPayment.
/// remainingAtReceipt`) and the anchor is the `Stopwatch` the snapshot was
/// born with — never `DateTime.now()`.
///
/// 🔴 This notifier **displays** and **asks again**. It never decides the
/// order is overdue: that is `is_payment_overdue` in a later answer, nothing
/// else (SCR-08 AC-3/AC-5). What it does decide is that the page must stop
/// showing the account: when the clock is at zero, or the reload failed,
/// `checking` is true until a good answer arrives — and while it is, the
/// server is asked again on a 5 → 30 s back-off, only while the screen is
/// open and the app is in front. A page with no clock polls every 60 s.
///
/// `autoDispose.family`, and every `Timer` dies with the provider
/// (`ref.onDispose`) so nothing ticks for a screen that is gone.
class PaymentCountdownNotifier extends Notifier<PaymentClock> {
  PaymentCountdownNotifier(this._orderId);

  final String _orderId;

  Timer? _timer;
  Duration _span = Duration.zero;
  Stopwatch? _stopwatch;

  /// Asks made since the page last looked healthy — drives the back-off.
  int _attempt = 0;

  @override
  PaymentClock build() {
    ref.onDispose(() => _timer?.cancel());
    _timer?.cancel();
    _timer = null;

    final async = ref.watch(orderPaymentViewModelProvider(_orderId));
    final foreground = ref.watch(paymentAppForegroundProvider);
    final snapshot = async.value;
    if (snapshot == null) return const PaymentClock();
    if (paymentViewKindOf(snapshot.payment) != PaymentViewKind.pending) {
      _attempt = 0;
      return const PaymentClock();
    }

    // The 404/503 answers have their own faces and say "stop asking".
    final error = async.hasError ? async.error : null;
    if (isOrderNotFound(error) || isPaymentDestinationNotConfigured(error)) {
      return const PaymentClock();
    }
    final reloadFailed = error != null;

    final Duration? span = snapshot.payment.remainingAtReceipt;
    _stopwatch = snapshot.stopwatch;
    _span = span ?? Duration.zero;
    final Duration? remaining = span == null ? null : _remaining();
    final bool atZero = remaining != null && remaining <= Duration.zero;
    final bool checking = reloadFailed || atZero;

    if (!checking) {
      _attempt = 0;
      if (!foreground) return PaymentClock(remaining: remaining);
      if (remaining == null) {
        _timer = Timer.periodic(paymentNoClockPollInterval, (_) => _ask());
      } else {
        _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
      }
      return PaymentClock(remaining: remaining);
    }

    // Checking. A request in flight will rebuild this when it lands.
    if (foreground && !async.isLoading) {
      _timer = Timer(paymentCheckDelay(_attempt), () {
        _attempt++;
        _ask();
      });
    }
    return PaymentClock(remaining: remaining, checking: true);
  }

  Duration _remaining() {
    final Duration remaining = _span - _stopwatch!.elapsed;
    return remaining.isNegative ? Duration.zero : remaining;
  }

  void _tick() {
    final Duration remaining = _remaining();
    if (remaining > Duration.zero) {
      state = PaymentClock(remaining: remaining);
      return;
    }
    // Reached zero. Hide the account, ask now, and let the answer decide.
    _timer?.cancel();
    _timer = null;
    state = const PaymentClock(remaining: Duration.zero, checking: true);
    _ask();
  }

  /// One ask. 🔴 Nothing here arms the next one: [build] is the only place a
  /// timer is armed — only while the screen is open, the app is in front and
  /// no request is in flight — and it runs again when the view model's state
  /// changes. That holds because the view model never leaves the state in
  /// `AsyncLoading`: every ask ends in a shown answer, or in the last settled
  /// state put back when the answer is dropped (`OrderPaymentViewModel`
  /// `_unstick`). If that guarantee broke, the checking face would stop asking
  /// for good — which is why a fallback timer here would be wrong too: it
  /// would ask from the background. (An earlier fallback was removed as
  /// unreachable; a dropped answer WAS a way to reach "no rebuild", fixed in
  /// the view model, with tests there and in `payment_countdown_provider_test`.)
  Future<void> _ask() =>
      ref.read(orderPaymentViewModelProvider(_orderId).notifier).refresh();
}

final paymentCountdownProvider = NotifierProvider.autoDispose
    .family<PaymentCountdownNotifier, PaymentClock, String>(
      PaymentCountdownNotifier.new,
    );
