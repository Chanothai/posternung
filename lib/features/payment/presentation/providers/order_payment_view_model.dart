import 'package:flutter_riverpod/flutter_riverpod.dart';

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

  // Every request — a load, a reload, a retry **and a claim** — takes a number
  // when it is sent, from this one counter. An answer older than the newest
  // one already shown is dropped (`ADR-0035` A12-D6): a slow reply to an
  // earlier ask must never paint over a newer one, and a read that was sent
  // before the claim must never pull the page back to "pay now" after the
  // claim's answer said "under review".
  int _sent = 0;
  int _shown = 0;

  // `async` so a synchronous throw underneath (a mocktail `thenThrow`) still
  // arrives as an `AsyncError`.
  @override
  Future<OrderPaymentSnapshot> build() async {
    final mine = ++_sent;
    final OrderPaymentSnapshot snapshot;
    try {
      snapshot = await _fetch();
    } catch (_) {
      // An old failure is as stale as an old answer.
      if (mine < _shown) return _onScreen();
      rethrow;
    }
    // 🔴 A reload or a claim may have answered while this first load was
    // still on its way (the buyer pulled to refresh, the app was resumed).
    // Returning this older answer would overwrite theirs — hand back what is
    // on screen instead.
    if (mine < _shown) return _onScreen();
    _shown = mine;
    return snapshot;
  }

  /// What is already shown, for a late [build] to hand back unchanged. A
  /// failed newer reload stays a failure.
  OrderPaymentSnapshot _onScreen() {
    final current = state;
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
    state = const AsyncLoading<OrderPaymentSnapshot>(); // keeps the old value
    final next = await AsyncValue.guard(_fetch);
    // autoDispose: the buyer may have left while this was in flight.
    if (!ref.mounted) return;
    if (mine < _shown) return; // a newer answer is already on screen
    _shown = mine;
    state = next;
  }

  /// The error view's button: unlike [refresh] it shows the spinner again,
  /// because the screen has nothing else to show. Ignored while a request is
  /// already on its way — a second press must not stack a second ask.
  Future<void> retry() async {
    if (state.isLoading) return;
    final mine = ++_sent;
    state = const AsyncLoading();
    final next = await AsyncValue.guard(_fetch);
    if (!ref.mounted) return; // see [refresh]
    if (mine < _shown) return;
    _shown = mine;
    state = next;
  }

  /// "ฉันโอนแล้ว" — `POST …/payment/claim`, no body. The answer goes through
  /// the same numbering as [refresh] (`ADR-0035` A12-D6), and what the page
  /// does with each outcome is the contract's: 200 → show the answer; 409 →
  /// ask again and show what the order really is; 404 → "not found"; 429 and
  /// anything else → report it to the button, which stays pressable.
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
        // Every request sent up to now was sent before this answer arrived,
        // so none of their answers may paint over it. (The server only moves
        // this order forward; the next real reload will catch up.)
        final newerAlreadyShown = mine < _shown;
        _shown = _sent + 1;
        if (ref.mounted && !newerAlreadyShown) state = AsyncData(snapshot);
        return PaymentClaimOutcome.applied;
      } on OrderException catch (e, stack) {
        if (!ref.mounted) return PaymentClaimOutcome.failed;
        if (isOrderTransitionNotAllowed(e)) {
          await refresh();
          return PaymentClaimOutcome.reloaded;
        }
        if (isOrderNotFound(e)) {
          if (ref.mounted && mine >= _shown) {
            _shown = mine;
            state = AsyncError(e, stack);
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
