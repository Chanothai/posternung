import 'package:dio/dio.dart';

import '../../../../core/error/backend_envelope.dart';
import '../../../../core/error/order_exception.dart';
import '../../../../core/utils/http_date.dart';
import '../models/order_payment_model.dart';

/// `GET /orders/{order_id}/payment` — read-only, the caller's own order (the
/// buyer comes from the Bearer token). Maps every `DioException` to a domain
/// `OrderException`.
///
/// 🔴 **No `logDebugDetail`, no `debugDetail`, anywhere in this file**
/// (SCR-08 AC-8, `security-baseline` §2): the success body is the shop's bank
/// account, and an error body on this path is somewhere a backend change
/// could one day echo it. The sibling data sources log `envelope.details` to
/// the debug console; this one must not, so the exception it throws carries
/// a `code` and the backend's own Thai `message` and nothing else.
/// `test/features/payment/payment_no_leak_test.dart` scans for the token.
abstract class PaymentRemoteDataSource {
  Future<OrderPaymentModel> getOrderPayment(String orderId);
}

class PaymentRemoteDataSourceImpl implements PaymentRemoteDataSource {
  PaymentRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  static const _dateHeader = 'date';

  // The id comes from the route, which comes from a deep link: encode it so
  // a crafted id cannot add path segments or a query to this request.
  static String _orderPaymentPath(String orderId) =>
      '/api/v1/orders/${Uri.encodeComponent(orderId)}/payment';

  @override
  Future<OrderPaymentModel> getOrderPayment(String orderId) => _guard(() async {
    final response = await _dio.get<Map<String, dynamic>>(
      _orderPaymentPath(orderId),
    );
    // The `Date` header is the server's clock at the instant it answered —
    // the only clock the countdown may be measured against. Dio lower-cases
    // header names; `headers[...]` so a duplicated `Date` cannot throw.
    return OrderPaymentModel.fromJson(response.data!).copyWith(
      serverReceivedAt: tryParseHttpDate(
        response.headers[_dateHeader]?.firstOrNull,
      ),
    );
  });

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DioException catch (e) {
      final envelope = backendErrorEnvelopeOf(e);
      if (envelope != null) throw OrderException.fromEnvelope(envelope);
      final status = e.response?.statusCode;
      if (status == null) throw const OrderException(code: 'network_error');
      if (status >= 500) throw const OrderException(code: 'server_error');
      throw const OrderException(code: 'unknown_error');
    } on OrderException {
      rethrow;
    } catch (_) {
      // A success body that does not parse. The error text is dropped on
      // purpose: a `FormatException`/`TypeError` can quote the source it
      // choked on, and that source is the bank account.
      throw const OrderException(code: 'payment_remote_guard_unexpected');
    }
  }
}
