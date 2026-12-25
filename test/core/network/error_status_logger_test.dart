// SCR-08 AC-8 — the debug console must not print an error body, on any
// route. `PrettyDioLogger.onError` used to print `err.response.data`
// whatever `responseBody` said (the "known residual gap" in api_client.dart).
// This drives a real Dio through the real interceptor, with an adapter that
// answers a 4xx/5xx carrying account-looking data in every place a logger
// could reach: body, `details`, headers and status message.

import 'dart:convert';
import 'dart:typed_data';

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mocktail/mocktail.dart';
import 'package:posternung/core/config/environment.dart';
import 'package:posternung/core/config/environment_provider.dart';
import 'package:posternung/core/network/api_client.dart';
import 'package:posternung/core/network/token_storage.dart';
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

  group('the app\'s REAL shared client (dioProvider), debug build', () {
    // Everything the run console could receive: `debugPrint` (our logger) and
    // `print` (PrettyDioLogger's default sink).
    Future<List<String>> consoleDuring(
      Future<void> Function(Dio dio) body,
    ) async {
      final console = <String>[];
      final oldDebugPrint = debugPrint;
      debugPrint = (String? m, {int? wrapWidth}) => console.add('$m');
      final storage = _MockTokenStorage();
      when(storage.readAccessToken).thenAnswer((_) async => null);
      final container = ProviderContainer(
        overrides: [
          environmentProvider.overrideWithValue(Environment.sit),
          tokenStorageProvider.overrideWithValue(storage),
        ],
      );
      try {
        await runZoned(
          () async => body(container.read(dioProvider)),
          zoneSpecification: ZoneSpecification(
            print: (self, parent, zone, line) => console.add(line),
          ),
        );
      } finally {
        debugPrint = oldDebugPrint;
        container.dispose();
      }
      return console;
    }

    test(
      'carries ErrorStatusLogger, and a 503 whose body/details/headers '
      'hold an account reaches the console as method, URL and status only',
      () async {
        late final bool hasLogger;
        final console = await consoleDuring((dio) async {
          hasLogger =
              dio.interceptors.whereType<ErrorStatusLogger>().length == 1;
          dio.httpClientAdapter = _Answer(503);
          await expectLater(
            dio.get<Object>('/api/v1/orders/abc/payment'),
            throwsA(isA<DioException>()),
          );
        });

        expect(hasLogger, isTrue);
        final all = console.join('\n');
        expect(all, contains('/api/v1/orders/abc/payment'));
        expect(all, contains('503'));
        for (final secret in [
          _fakeAccountNo,
          _fakeAccountName,
          'bank_transfer',
          'PAYMENT_DESTINATION_NOT_CONFIGURED',
          'ยังไม่พร้อม',
        ]) {
          expect(
            all,
            isNot(contains(secret)),
            reason: 'console leaked "$secret"',
          );
        }
      },
    );
  });

  test('a DioException whose `message` and `error` carry an account prints '
      'neither — only method, URL and the type', () async {
    dio.httpClientAdapter = _ThrowingWith(
      message: 'boom $_fakeAccountNo',
      error: 'FormatException: $_fakeAccountName',
    );
    await expectLater(dio.get<Object>('/x'), throwsA(isA<DioException>()));
    expect(lines.single, isNot(contains(_fakeAccountNo)));
    expect(lines.single, isNot(contains(_fakeAccountName)));
    expect(lines.single, isNot(contains('boom')));
    expect(lines.single, contains('unknown'));
  });
}

class _MockTokenStorage extends Mock implements TokenStorage {}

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

class _ThrowingWith implements HttpClientAdapter {
  _ThrowingWith({required this.message, required this.error});
  final String message;
  final Object error;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => throw DioException(
    requestOptions: options,
    message: message,
    error: error,
  );

  @override
  void close({bool force = false}) {}
}
