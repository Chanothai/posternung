import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/order_payment_snapshot.dart';
import 'payment_providers.dart';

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

  // `async` so a synchronous throw underneath (a mocktail `thenThrow`) still
  // arrives as an `AsyncError`.
  // Every request takes a number when it is sent. An answer older than the
  // newest one already shown is dropped (`ADR-0035` A12-D6): a slow reply to
  // an earlier ask must never paint over a newer one.
  int _sent = 0;
  int _shown = 0;

  // `async` so a synchronous throw underneath (a mocktail `thenThrow`) still
  // arrives as an `AsyncError`.
  @override
  Future<OrderPaymentSnapshot> build() async {
    final mine = ++_sent;
    final snapshot = await _fetch();
    if (mine > _shown) _shown = mine;
    return snapshot;
  }

  Future<OrderPaymentSnapshot> _fetch() async {
    // Read before the `await`: `ref` must not be touched once the screen is
    // gone, and the stopwatch has to start *after* the answer is in hand.
    final getOrderPayment = ref.read(getOrderPaymentProvider);
    final newStopwatch = ref.read(paymentStopwatchFactoryProvider);
    final payment = await getOrderPayment(_orderId);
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
  /// because the screen has nothing else to show.
  Future<void> retry() async {
    final mine = ++_sent;
    state = const AsyncLoading();
    final next = await AsyncValue.guard(_fetch);
    if (!ref.mounted) return; // see [refresh]
    if (mine < _shown) return;
    _shown = mine;
    state = next;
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
