import '../../../../core/error/debug_log.dart';
import '../../../../core/error/order_exception.dart';
import '../../domain/entities/paginated_orders.dart';
import '../../domain/repositories/orders_repository.dart';
import '../datasources/orders_remote_data_source.dart';

class OrdersRepositoryImpl implements OrdersRepository {
  OrdersRepositoryImpl(this._remoteDataSource);

  final OrdersRemoteDataSource _remoteDataSource;

  @override
  Future<PaginatedOrders> listMyOrders({
    required int limit,
    required int offset,
  }) async {
    try {
      final model = await _remoteDataSource.listMyOrders(
        limit: limit,
        offset: offset,
      );
      return model.toEntity();
    } on OrderException {
      rethrow;
    } catch (e) {
      throw OrderException(
        code: 'orders_repo_list_unexpected',
        debugDetail: logDebugDetail(e.toString(), source: 'orders_repo_list'),
      );
    }
  }
}
