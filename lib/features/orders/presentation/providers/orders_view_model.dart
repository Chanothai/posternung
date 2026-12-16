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
  Future<void> refresh() async {
    state = await AsyncValue.guard(_fetch);
  }

  /// The error view's button: unlike [refresh] it shows the spinner again,
  /// because the screen currently has nothing else to show.
  Future<void> retry() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_fetch);
  }
}

final ordersViewModelProvider =
    AsyncNotifierProvider<OrdersViewModel, PaginatedOrders>(
      OrdersViewModel.new,
      // Riverpod 3 would otherwise retry a failed build() 10x on its own;
      // this screen has an explicit retry button (same as
      // `posterDetailViewModelProvider`).
      retry: (retryCount, error) => null,
    );
