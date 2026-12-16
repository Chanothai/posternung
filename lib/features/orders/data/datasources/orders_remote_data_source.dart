import 'package:dio/dio.dart';

import '../../../../core/error/backend_envelope.dart';
import '../../../../core/error/debug_log.dart';
import '../../../../core/error/order_exception.dart';
import '../models/paginated_orders_model.dart';

/// `GET /orders` — read-only, the caller's own orders (the buyer comes from
/// the Bearer token; the endpoint takes no user parameter). Maps every
/// `DioException` to a domain `OrderException`, same shape as
/// `CheckoutRemoteDataSource`.
abstract class OrdersRemoteDataSource {
  Future<PaginatedOrdersModel> listMyOrders({
    required int limit,
    required int offset,
  });
}

class OrdersRemoteDataSourceImpl implements OrdersRemoteDataSource {
  OrdersRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  static const _orders = '/api/v1/orders';

  @override
  Future<PaginatedOrdersModel> listMyOrders({
    required int limit,
    required int offset,
  }) => _guard(() async {
    final response = await _dio.get<Map<String, dynamic>>(
      _orders,
      queryParameters: {'limit': limit, 'offset': offset},
    );
    return PaginatedOrdersModel.fromJson(response.data!);
  });

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DioException catch (e) {
      final envelope = backendErrorEnvelopeOf(e);
      if (envelope != null) {
        throw OrderException.fromEnvelope(
          envelope,
          debugDetail: logDebugDetail(
            envelope.details,
            source: 'orders_remote_envelope',
          ),
        );
      }
      final status = e.response?.statusCode;
      if (status == null) throw const OrderException(code: 'network_error');
      if (status >= 500) throw const OrderException(code: 'server_error');
      throw const OrderException(code: 'unknown_error');
    } on OrderException {
      rethrow;
    } catch (e) {
      // A success body that doesn't parse — fixed code, never built from
      // `e.runtimeType` (ADR-0017 D6).
      throw OrderException(
        code: 'orders_remote_guard_unexpected',
        debugDetail: logDebugDetail(
          e.toString(),
          source: 'orders_remote_guard',
        ),
      );
    }
  }
}
