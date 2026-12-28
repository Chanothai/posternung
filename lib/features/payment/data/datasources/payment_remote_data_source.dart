import 'package:dio/dio.dart';

import '../../../../core/error/backend_envelope.dart';
import '../../../../core/error/order_exception.dart';
import '../../../../core/utils/http_date.dart';
import '../models/order_payment_model.dart';

/// `GET /orders/{order_id}/payment` — read-only, the caller's own order (the
/// buyer comes from the Bearer token) — and `POST …/payment/claim`, the
/// buyer's "ฉันโอนแล้ว". Maps every `DioException` to a domain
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

  /// `POST /orders/{order_id}/payment/claim`. **No request body** — not the
  /// amount, not a transfer time, not a file (`ADR-0035` A12-D1,
  /// `ADR-0029` A2-D4): the server knows what the order costs. Answers with
  /// the same shape as the GET; pressing twice is safe (A12-D2: 200, same
  /// body, nothing new written).
  Future<OrderPaymentModel> claimOrderPayment(String orderId);
}

class PaymentRemoteDataSourceImpl implements PaymentRemoteDataSource {
  PaymentRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  static const _dateHeader = 'date';

  // The id comes from the route, which comes from a deep link: encode it so
  // a crafted id cannot add path segments or a query to this request.
  static String _orderPaymentPath(String orderId) =>
      '/api/v1/orders/${Uri.encodeComponent(orderId)}/payment';

  static String _orderPaymentClaimPath(String orderId) =>
      '${_orderPaymentPath(orderId)}/claim';

  @override
  Future<OrderPaymentModel> getOrderPayment(String orderId) => _guard(
    () async => _parse(
      await _dio.get<Map<String, dynamic>>(_orderPaymentPath(orderId)),
    ),
  );

  @override
  Future<OrderPaymentModel> claimOrderPayment(String orderId) => _guard(
    // Deliberately no `data:` argument — the contract forbids a body here
    // (`security-baseline` §4: the client asserts nothing about money). The
    // test checks that `null` is what actually went out.
    () async => _parse(
      await _dio.post<Map<String, dynamic>>(_orderPaymentClaimPath(orderId)),
    ),
    claimRoute: true,
  );

  // The `Date` header is the server's clock at the instant it answered —
  // the only clock the countdown may be measured against. Dio lower-cases
  // header names; `headers[...]` so a duplicated `Date` cannot throw.
  OrderPaymentModel _parse(Response<Map<String, dynamic>> response) =>
      OrderPaymentModel.fromJson(response.data!).copyWith(
        serverReceivedAt: tryParseHttpDate(
          response.headers[_dateHeader]?.firstOrNull,
        ),
      );

  // The contract's code for the claim's 429 (`PAYMENT_CLAIM_RATE_LIMITED`);
  // the presentation layer matches on the same string.
  static const String _claimRateLimitedCode = 'PAYMENT_CLAIM_RATE_LIMITED';

  Future<T> _guard<T>(
    Future<T> Function() action, {
    bool claimRoute = false,
  }) async {
    try {
      return await action();
    } on DioException catch (e) {
      final envelope = backendErrorEnvelopeOf(e);
      if (envelope != null) throw OrderException.fromEnvelope(envelope);
      final status = e.response?.statusCode;
      if (status == null) throw const OrderException(code: 'network_error');
      if (status >= 500) throw const OrderException(code: 'server_error');
      // A 429 from a proxy has no envelope; on the claim it still means
      // "too many presses" (A12-D2), not "unknown".
      if (status == 429 && claimRoute) {
        throw const OrderException(code: _claimRateLimitedCode);
      }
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
