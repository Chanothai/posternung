import '../entities/paginated_orders.dart';

abstract class OrdersRepository {
  /// `GET /orders` — the caller's own orders, newest first. Throws
  /// `OrderException` on failure.
  Future<PaginatedOrders> listMyOrders({
    required int limit,
    required int offset,
  });
}
