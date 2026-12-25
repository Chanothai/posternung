// SCR-08 AC-8 — the debug console must not print an error body, on any
// route. `PrettyDioLogger.onError` used to print `err.response.data`
// whatever `responseBody` said (the "known residual gap" in api_client.dart).
// This drives a real Dio through the real interceptor, with an adapter that
// answers a 4xx/5xx carrying account-looking data in every place a logger
// could reach: body, `details`, headers and status message.

import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posternung/core/network/error_status_logger.dart';

const _fakeAccountNo = '1111111111';
const _fakeAccountName = 'ชื่อบัญชีปลอม สมมติ';

class _Answer implements HttpClientAdapter {
  _Answer(this.status);
  final int status;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromString(
    jsonEncode({
      'error_code': 'PAYMENT_DESTINATION_NOT_CONFIGURED',
      'message': 'ยังไม่พร้อมรับชำระเงิน กรุณาติดต่อร้าน',
      'details': [
        {
          'field': 'bank_transfer',
          'message': '$_fakeAccountNo $_fakeAccountName',
        },
      ],
    }),
    status,
    headers: {
      Headers.contentTypeHeader: ['application/json'],
      'x-echo': [_fakeAccountNo],
    },
    statusMessage: _fakeAccountNo,
  );

  @override
  void close({bool force = false}) {}
}

void main() {
  late List<String> lines;
  late Dio dio;

  setUp(() {
    lines = <String>[];
    dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'))
      ..interceptors.add(ErrorStatusLogger(logPrint: (o) => lines.add('$o')));
  });

  for (final status in [404, 503]) {
    test('a $status prints method, URL and status — and no byte of the body, '
        'details, header or status message', () async {
      dio.httpClientAdapter = _Answer(status);

      await expectLater(
        dio.get<Object>('/api/v1/orders/abc/payment'),
        throwsA(isA<DioException>()),
      );

      expect(lines, hasLength(1));
      expect(lines.single, contains('GET'));
      expect(lines.single, contains('/api/v1/orders/abc/payment'));
      expect(lines.single, contains('$status'));
      for (final secret in [
        _fakeAccountNo,
        _fakeAccountName,
        'bank_transfer',
        'PAYMENT_DESTINATION_NOT_CONFIGURED',
        'ยังไม่พร้อม',
      ]) {
        expect(
          lines.single,
          isNot(contains(secret)),
          reason: 'the error line leaked "$secret"',
        );
      }
    });
  }

  test('the error still reaches the caller untouched — logging is not '
      'sanitising', () async {
    dio.httpClientAdapter = _Answer(503);
    try {
      await dio.get<Object>('/x');
      fail('expected a DioException');
    } on DioException catch (e) {
      expect(e.response?.statusCode, 503);
      expect(
        (e.response?.data as Map)['error_code'],
        'PAYMENT_DESTINATION_NOT_CONFIGURED',
      );
    }
  });

  test(
    'a transport failure with no response names its type, not a status',
    () async {
      dio.httpClientAdapter = _Throwing();
      await expectLater(dio.get<Object>('/x'), throwsA(isA<DioException>()));
      expect(lines.single, contains('connectionError'));
    },
  );
}

class _Throwing implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => throw DioException.connectionError(
    requestOptions: options,
    reason: 'refused',
  );

  @override
  void close({bool force = false}) {}
}
