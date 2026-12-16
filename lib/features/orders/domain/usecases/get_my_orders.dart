import '../entities/paginated_orders.dart';
import '../repositories/orders_repository.dart';

class GetMyOrders {
  const GetMyOrders(this._repository);

  final OrdersRepository _repository;

  /// The contract's maximum page (`limit` ≤ 100). The small SCR-09 has no
  /// paging UI, so it asks for the biggest page once and says when the
  /// server holds more.
  static const int pageSize = 100;

  Future<PaginatedOrders> call() =>
      _repository.listMyOrders(limit: pageSize, offset: 0);
}
