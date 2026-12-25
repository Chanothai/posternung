import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/catalog/order_status.dart';
import '../../../../core/error/order_exception.dart';
import '../../domain/entities/order_payment.dart';
import '../payment_error_display.dart';
import '../state/order_payment_snapshot.dart';
import 'payment_providers.dart';

/// How a "ฉันโอนแล้ว" press ended, for the claim button's own state.
enum PaymentClaimOutcome {
  /// 200 — the answer is the page now (or a newer answer already was).
  applied,

  /// 409 — the order is not claimable; the page was reloaded to show what it
  /// really is.
  reloaded,

  /// 404 — the page shows "not found".
  notFound,

  /// 429.
  rateLimited,

  /// Anything else: the buyer may press again.
  failed,
}

/// Drives `OrderPaymentScreen` — one instance per `orderId` (family).
/// `AsyncValue` already covers loading/data/error; 404 and 503 arrive as an
/// `AsyncError` carrying an `OrderException` and the screen gives each its
/// own face.
///
/// 🔴 Holds the bank account in memory for as long as the screen is open and
/// not a moment longer — the provider below is `autoDispose` and nothing
/// here (or anywhere in `features/payment/`) writes it to prefs, secure
/// storage, a cache or a log (`BR-P11`, SCR-08 AC-13).
class OrderPaymentViewModel extends AsyncNotifier<OrderPaymentSnapshot> {
  OrderPaymentViewModel(this._orderId);

  final String _orderId;

  // What decides whether an answer is shown (`ADR-0035` A12-D6). An order only
  // moves forward — AWAITING_PAYMENT, then PAYMENT_REVIEW, then anything
  // else — so the *status* in an answer is the first judge, the order the
  // requests were sent in only the second:
  //   1. an answer further along than anything seen is always shown, however
  //      old the request (a claim's "under review" beats a GET that was sent
  //      after it and answered before it);
  //   2. an answer behind what is already known is always dropped (a late
  //      "pay now" never paints over "under review"; a claim's "under review"
  //      never pulls a "confirmed" back);
  //   3. at the same stage the newest request wins, as before.
  // A failure is dropped once the claim has been answered 200, and otherwise
  // follows the request order.
  int _sent = 0;
  int _shown = 0;
  int _furthest = -1; // furthest status rank in any answer received
  bool _claimAnswered = false;

  // GET-type requests (a reload, a retry, the first load) still on the way.
  // When the last one lands and its answer is dropped, the page must not be
  // left in `AsyncLoading` with nothing coming to end it.
  int _inFlight = 0;
  AsyncValue<OrderPaymentSnapshot>? _settled; // what the page last settled on

  static int? _rank(OrderPaymentSnapshot snapshot) =>
      switch (snapshot.payment.status) {
        OrderStatus.awaitingPayment => 0,
        OrderStatus.paymentReview => 1,
        null => null,
        _ => 2,
      };

  // Decides one answer; `true` = show it. Records what it learns.
  bool _admit(int mine, AsyncValue<OrderPaymentSnapshot> answer) {
    final int? rank = answer.hasError ? null : _rank(answer.requireValue);
    final bool show;
    if (answer.hasError) {
      show = !_claimAnswered && mine >= _shown;
    } else if (rank != null && rank > _furthest) {
      show = true;
    } else if (rank != null && rank < _furthest) {
      show = false;
    } else {
      show = mine >= _shown;
    }
    if (rank != null && rank > _furthest) _furthest = rank;
    if (show && mine > _shown) _shown = mine;
    return show;
  }

  void _settle(AsyncValue<OrderPaymentSnapshot> next) {
    _settled = next;
    state = next;
  }

  // L-9: once the claim got its 200 an error never replaces the page (the
  // order is under review and stays so). But a reload that fails *after* that —
  // the newest request, so nobody else will answer for it — must not vanish:
  // it is let through as an error stacked on the answer already shown, which
  // keeps the page and lets the screen say the reload failed. "Not found" and
  // "no account" are answers about the order, not about the reload, so they
  // stay dropped.
  bool _isFailedReloadAfterClaim(
    int mine,
    AsyncValue<OrderPaymentSnapshot> a,
  ) =>
      a.hasError &&
      _claimAnswered &&
      mine >= _shown &&
      !isOrderNotFound(a.error) &&
      !isPaymentDestinationNotConfigured(a.error);

  // A dropped answer ends its own "loading" if nothing else is coming.
  void _unstick() {
    final settled = _settled;
    if (_inFlight == 0 && state.isLoading && settled != null) state = settled;
  }

  // `async` so a synchronous throw underneath (a mocktail `thenThrow`) still
  // arrives as an `AsyncError`.
  @override
  Future<OrderPaymentSnapshot> build() async {
    final mine = ++_sent;
    _inFlight++;
    final AsyncValue<OrderPaymentSnapshot> answer = await AsyncValue.guard(
      _fetch,
    );
    _inFlight--;
    // A reload or a claim may have answered while this first load was still
    // on its way; if so, hand back what is on screen, not this older answer.
    if (!_admit(mine, answer)) return _onScreen();
    _settled = answer;
    if (answer.hasError) {
      Error.throwWithStackTrace(answer.error!, answer.stackTrace!);
    }
    return answer.requireValue;
  }

  /// What is already shown, for a late [build] to hand back unchanged. A
  /// failed newer reload stays a failure.
  OrderPaymentSnapshot _onScreen() {
    final current = _settled ?? state;
    if (current.hasError) {
      Error.throwWithStackTrace(
        current.error!,
        current.stackTrace ?? StackTrace.current,
      );
    }
    return current.requireValue;
  }

  Future<OrderPaymentSnapshot> _fetch() => _snapshotOf(
    ref.read(getOrderPaymentProvider).call,
    ref.read(paymentStopwatchFactoryProvider),
  );

  // Read before the `await`: `ref` must not be touched once the screen is
  // gone, and the stopwatch has to start *after* the answer is in hand.
  Future<OrderPaymentSnapshot> _snapshotOf(
    Future<OrderPayment> Function(String orderId) ask,
    Stopwatch Function() newStopwatch,
  ) async {
    final payment = await ask(_orderId);
    return OrderPaymentSnapshot(payment: payment, stopwatch: newStopwatch());
  }

  /// Pull-to-refresh, app-resume, countdown-reached-zero and the checking
  /// poll. What is on screen stays put while the request runs, but the state
  /// is `AsyncLoading` *with* the previous value/error, so the screen can say
  /// "updating". A failure stacks on the previous value (`hasValue` and
  /// `hasError` both true).
  Future<void> refresh() async {
    final mine = ++_sent;
    _inFlight++;
    state = const AsyncLoading<OrderPaymentSnapshot>(); // keeps the old value
    final next = await AsyncValue.guard(_fetch);
    // autoDispose: the buyer may have left while this was in flight.
    if (!ref.mounted) return;
    _inFlight--;
    if (_admit(mine, next) || _isFailedReloadAfterClaim(mine, next)) {
      _settle(next);
    } else {
      _unstick();
    }
  }

  /// The error view's button: unlike [refresh] it shows the spinner again,
  /// because the screen has nothing else to show. Ignored while a request is
  /// already on its way — a second press must not stack a second ask.
  Future<void> retry() async {
    if (state.isLoading) return;
    final mine = ++_sent;
    _inFlight++;
    state = const AsyncLoading();
    final next = await AsyncValue.guard(_fetch);
    if (!ref.mounted) return; // see [refresh]
    _inFlight--;
    // No `_isFailedReloadAfterClaim` here (unlike [refresh]): the error view
    // that calls this exists only while there is no answer on screen, and once
    // the claim got its 200 there always is one — a failure stacks on it.
    if (_admit(mine, next)) {
      _settle(next);
    } else {
      _unstick();
    }
  }

  /// "ฉันโอนแล้ว" — `POST …/payment/claim`, no body. The answer is judged like
  /// any other (see the rules above), and what the page does with each
  /// outcome is the contract's: 200 → show the answer; 409 → ask again and
  /// show what the order really is; 404 → "not found"; 429 and anything else
  /// → report it to the button, which stays pressable.
  ///
  /// Keeps the provider alive until it has settled: a buyer who leaves the
  /// page right after pressing must not lose the answer (the order list is
  /// reloaded from it).
  Future<PaymentClaimOutcome> claim() async {
    final keepAlive = ref.keepAlive();
    try {
      final mine = ++_sent;
      final claimOrder = ref.read(claimOrderPaymentProvider);
      final newStopwatch = ref.read(paymentStopwatchFactoryProvider);
      try {
        final snapshot = await _snapshotOf(claimOrder.call, newStopwatch);
        if (!ref.mounted) return PaymentClaimOutcome.applied;
        // The server has accepted it: from here no failure may replace it.
        _claimAnswered = true;
        final answer = AsyncData<OrderPaymentSnapshot>(snapshot);
        if (_admit(mine, answer)) {
          _settle(answer);
        } else {
          _unstick();
        }
        return PaymentClaimOutcome.applied;
      } on OrderException catch (e, stack) {
        if (!ref.mounted) return PaymentClaimOutcome.failed;
        if (isOrderTransitionNotAllowed(e)) {
          await refresh();
          return PaymentClaimOutcome.reloaded;
        }
        if (isOrderNotFound(e)) {
          final answer = AsyncError<OrderPaymentSnapshot>(e, stack);
          if (_admit(mine, answer)) {
            _settle(answer);
          } else {
            _unstick();
          }
          return PaymentClaimOutcome.notFound;
        }
        return isPaymentClaimRateLimited(e)
            ? PaymentClaimOutcome.rateLimited
            : PaymentClaimOutcome.failed;
      } catch (_) {
        return PaymentClaimOutcome.failed;
      }
    } finally {
      keepAlive.close();
    }
  }
}

/// 🔴 `autoDispose` (SCR-08 AC-13): a plain `AsyncNotifierProvider` is not
/// auto-disposing in Riverpod 3, and this one holds the shop's account number
/// — it must not outlive the screen, nor be there for user B to find after
/// user A signs out. `test/core/riverpod_lifetime_test.dart` fails if the
/// modifier is dropped.
final orderPaymentViewModelProvider = AsyncNotifierProvider.autoDispose
    .family<OrderPaymentViewModel, OrderPaymentSnapshot, String>(
      OrderPaymentViewModel.new,
      // Riverpod 3 would retry a failed build() 10x on its own; a 404 or
      // 503 here is an answer, not a glitch, and the screen has an
      // explicit retry button.
      retry: (retryCount, error) => null,
    );
