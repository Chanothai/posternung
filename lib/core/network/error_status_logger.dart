import 'package:dio/dio.dart';

/// Debug-console line for a failed request: method, URL and status — and
/// nothing the response carried.
///
/// Exists because `PrettyDioLogger.onError` prints `err.response.data` for
/// every bad-response error no matter what `responseBody` says, and the one
/// endpoint family that cannot afford that is `GET /orders/{id}/payment`
/// (SCR-08 AC-8, `security-baseline` §2): an error body there is a place a
/// future backend change could put bank-account data. `PrettyDioLogger` is
/// therefore built with `error: false` and this interceptor owns the error
/// line for **every** route on the shared client, so the guarantee does not
/// depend on a per-path filter someone has to remember to extend.
///
/// It reads `requestOptions.method`/`uri` and `response?.statusCode` only —
/// never `response.data`, `response.headers`, `message` or `error`. It
/// always forwards the original error untouched (`handler.next(err)`), so
/// nothing downstream (the envelope parser, the auth interceptor) can tell
/// it is there.
class ErrorStatusLogger extends Interceptor {
  ErrorStatusLogger({required this.logPrint});

  final void Function(Object object) logPrint;

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final status = err.response?.statusCode;
    logPrint(
      'DioError ║ ${err.requestOptions.method} ${err.requestOptions.uri} '
      '║ ${status ?? err.type.name}',
    );
    handler.next(err);
  }
}
