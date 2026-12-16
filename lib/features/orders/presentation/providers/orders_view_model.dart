import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/paginated_orders.dart';
import 'orders_providers.dart';

/// Drives `OrdersScreen`. `AsyncValue` already covers loading/data/error —
/// no hand-rolled state. No polling and no clock: whether an order is
/// overdue is the server's answer at fetch time.
class OrdersViewModel extends AsyncNotifier<PaginatedOrders> {
  // `async` so a synchronous throw underneath (a mocktail `thenThrow`)
  // still arrives as an `AsyncError`.
  @override
  Future<PaginatedOrders> build() async => _fetch();

  Future<PaginatedOrders> _fetch() => ref.read(getMyOrdersProvider)();

  /// Pull-to-refresh / retry. Doesn't flip to `AsyncLoading` first, so the
  /// list stays on screen while `RefreshIndicator` spins.
  ///
  /// If the fetch fails while a list is already on screen, Riverpod stacks
  /// the error on the previous value (`hasValue` and `hasError` both true —
  /// pinned by the view-model test), so the screen keeps the list and says
  /// so on the side (`ADR-0036` D1 — the same `!hasValue` intent).
  Future<void> refresh() async {
    final next = await AsyncValue.guard(_fetch);
    // autoDispose: the buyer may have left the tab while this was in flight;
    // writing `state` on a disposed notifier throws `UnmountedRefException`.
    if (!ref.mounted) return;
    state = next;
  }

  /// The error view's button: unlike [refresh] it shows the spinner again,
  /// because the screen currently has nothing else to show.
  Future<void> retry() async {
    state = const AsyncLoading();
    final next = await AsyncValue.guard(_fetch);
    if (!ref.mounted) return; // see [refresh]
    state = next;
  }
}

/// 🔴 `autoDispose`: a plain `AsyncNotifierProvider` is **not**
/// auto-disposing in Riverpod 3 (same finding as `checkoutViewModelProvider`,
/// F1). Without it the list outlives the screen — user B signing in on the
/// same process would see user A's orders until a manual refresh, and an
/// order placed while the tab was away would not appear on return. The
/// orders tab sits behind `AuthGate`, so sign-out unmounts it and drops
/// this state with it.
final ordersViewModelProvider =
    AsyncNotifierProvider.autoDispose<OrdersViewModel, PaginatedOrders>(
      OrdersViewModel.new,
      // Riverpod 3 would otherwise retry a failed build() 10x on its own;
      // this screen has an explicit retry button (same as
      // `posterDetailViewModelProvider`).
      retry: (retryCount, error) => null,
    );
