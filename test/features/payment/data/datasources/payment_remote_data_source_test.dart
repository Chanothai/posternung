import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:posternung/core/error/order_exception.dart';
import 'package:posternung/features/payment/presentation/payment_error_display.dart';
import 'package:posternung/features/payment/data/datasources/payment_remote_data_source.dart';

import '../../../../support/payment_fixtures.dart';

class _MockDio extends Mock implements Dio {}

const _orderId = '11111111-1111-1111-1111-111111111111';

DioException _dioError(int status, {Object? data}) {
  final requestOptions = RequestOptions(path: '/');
  return DioException.badResponse(
    statusCode: status,
    requestOptions: requestOptions,
    response: Response(
      statusCode: status,
      data: data,
      requestOptions: requestOptions,
    ),
  );
}

void main() {
  late _MockDio dio;
  late PaymentRemoteDataSourceImpl dataSource;

  setUp(() {
    dio = _MockDio();
    dataSource = PaymentRemoteDataSourceImpl(dio);
  });

  void stubGet(Future<Response<Map<String, dynamic>>> Function() answer) =>
      when(
        () => dio.get<Map<String, dynamic>>(any()),
      ).thenAnswer((_) => answer());

  void stubThrow(Object error) =>
      when(() => dio.get<Map<String, dynamic>>(any())).thenThrow(error);

  Response<Map<String, dynamic>> ok({Map<String, List<String>>? headers}) =>
      Response(
        data: orderPaymentJson(),
        headers: Headers.fromMap(headers ?? {}),
        requestOptions: RequestOptions(path: '/'),
      );

  test('GETs /api/v1/orders/{id}/payment — the id in the path, no query, no '
      'body', () async {
    stubGet(() async => ok());

    await dataSource.getOrderPayment(_orderId);

    final captured = verify(
      () => dio.get<Map<String, dynamic>>(captureAny()),
    ).captured;
    expect(captured.single, '/api/v1/orders/$_orderId/payment');
  });

  test('the response `Date` header becomes serverReceivedAt (the clock the '
      'countdown is measured against)', () async {
    stubGet(
      () async => ok(
        headers: {
          'date': ['Fri, 25 Dec 2026 12:30:00 GMT'],
        },
      ),
    );
    final model = await dataSource.getOrderPayment(_orderId);
    expect(model.serverReceivedAt, DateTime.utc(2026, 12, 25, 12, 30));
  });

  test('🔴 a DUPLICATED Date header does not throw: the first value is used '
      '(Dio\'s `headers.value` would throw on two)', () async {
    stubGet(
      () async => ok(
        headers: {
          'date': [
            'Fri, 25 Dec 2026 12:30:00 GMT',
            'Fri, 25 Dec 2026 12:31:00 GMT',
          ],
        },
      ),
    );
    final model = await dataSource.getOrderPayment(_orderId);
    expect(model.serverReceivedAt, DateTime.utc(2026, 12, 25, 12, 30));
  });

  test('🔴 the order id is encoded before it goes into the path: a crafted '
      'deep-link id cannot add segments or a query', () async {
    stubGet(() async => ok());
    await dataSource.getOrderPayment('../x/y?z=1#f');
    final captured = verify(
      () => dio.get<Map<String, dynamic>>(captureAny()),
    ).captured;
    final path = captured.single as String;
    expect(path, '/api/v1/orders/..%2Fx%2Fy%3Fz%3D1%23f/payment');
    expect(Uri.parse(path).pathSegments, hasLength(5));
    expect(Uri.parse(path).hasQuery, isFalse);
  });

  test('a missing or malformed Date header is null, not a failure', () async {
    stubGet(() async => ok());
    expect(
      (await dataSource.getOrderPayment(_orderId)).serverReceivedAt,
      isNull,
    );
    stubGet(
      () async => ok(
        headers: {
          'date': ['not a date'],
        },
      ),
    );
    expect(
      (await dataSource.getOrderPayment(_orderId)).serverReceivedAt,
      isNull,
    );
  });

  group(
    'error mapping — nothing Dio escapes, nothing account-shaped stays',
    () {
      test('404 ORDER_NOT_FOUND keeps its code', () {
        stubThrow(
          _dioError(
            404,
            data: {
              'error_code': 'ORDER_NOT_FOUND',
              'message': 'ไม่พบคำสั่งซื้อนี้',
              'details': null,
            },
          ),
        );
        expect(
          () => dataSource.getOrderPayment(_orderId),
          throwsA(
            isA<OrderException>().having(
              (e) => e.code,
              'code',
              'ORDER_NOT_FOUND',
            ),
          ),
        );
      });

      test('503 PAYMENT_DESTINATION_NOT_CONFIGURED keeps its code', () {
        stubThrow(
          _dioError(
            503,
            data: {
              'error_code': 'PAYMENT_DESTINATION_NOT_CONFIGURED',
              'message': 'ยังไม่พร้อมรับชำระเงิน กรุณาติดต่อร้าน',
              'details': null,
            },
          ),
        );
        expect(
          () => dataSource.getOrderPayment(_orderId),
          throwsA(
            isA<OrderException>().having(
              (e) => e.code,
              'code',
              'PAYMENT_DESTINATION_NOT_CONFIGURED',
            ),
          ),
        );
      });

      test(
        '🔴 AC-8 mutation: a `bank_transfer` row in `details` never reaches '
        'the exception — no debugDetail, nothing in toString, no typed field',
        () async {
          stubThrow(
            _dioError(
              503,
              data: {
                'error_code': 'PAYMENT_DESTINATION_NOT_CONFIGURED',
                'message': 'ยังไม่พร้อมรับชำระเงิน กรุณาติดต่อร้าน',
                'details': [
                  {'field': 'bank_transfer', 'message': bankSetA.accountNo},
                  {'field': 'account_no', 'message': bankSetA.accountNo},
                ],
              },
            ),
          );
          Object? caught;
          try {
            await dataSource.getOrderPayment(_orderId);
          } catch (e) {
            caught = e;
          }
          final e = caught as OrderException;
          expect(e.debugDetail, isNull);
          expect('$e', isNot(contains(bankSetA.accountNo)));
          expect(e.displayMessage, isNot(contains(bankSetA.accountNo)));
          expect(e.orderNo, isNull);
          expect(e.validationFields, isEmpty);
        },
      );

      test('no response -> network_error', () {
        stubThrow(
          DioException.connectionError(
            requestOptions: RequestOptions(path: '/'),
            reason: 'refused',
          ),
        );
        expect(
          () => dataSource.getOrderPayment(_orderId),
          throwsA(
            isA<OrderException>().having(
              (e) => e.code,
              'code',
              'network_error',
            ),
          ),
        );
      });

      test('non-envelope 5xx -> server_error; non-envelope 4xx -> unknown', () {
        stubThrow(_dioError(502, data: '<html>bad gateway</html>'));
        expect(
          () => dataSource.getOrderPayment(_orderId),
          throwsA(
            isA<OrderException>().having((e) => e.code, 'code', 'server_error'),
          ),
        );
        stubThrow(_dioError(418, data: 'teapot'));
        expect(
          () => dataSource.getOrderPayment(_orderId),
          throwsA(
            isA<OrderException>().having(
              (e) => e.code,
              'code',
              'unknown_error',
            ),
          ),
        );
      });

      test('a 200 body that does not parse -> a fixed code with no error text, '
          'because a FormatException/TypeError can quote the account it '
          'choked on', () async {
        stubGet(
          () async => Response(
            data: {
              ...orderPaymentJson(),
              'total_amount': 1250, // wrong type, with an account beside it
            },
            requestOptions: RequestOptions(path: '/'),
          ),
        );
        Object? caught;
        try {
          await dataSource.getOrderPayment(_orderId);
        } catch (e) {
          caught = e;
        }
        final e = caught as OrderException;
        expect(e.code, 'payment_remote_guard_unexpected');
        expect(e.debugDetail, isNull);
      });
    },
  );

  group('claimOrderPayment — POST /orders/{id}/payment/claim', () {
    void stubPost(Future<Response<Map<String, dynamic>>> Function() answer) =>
        when(
          () => dio.post<Map<String, dynamic>>(any(), data: any(named: 'data')),
        ).thenAnswer((_) => answer());

    void stubPostThrow(Object error) => when(
      () => dio.post<Map<String, dynamic>>(any(), data: any(named: 'data')),
    ).thenThrow(error);

    Response<Map<String, dynamic>> claimed({
      Map<String, List<String>>? headers,
    }) => Response(
      data: orderPaymentJson(
        status: 'PAYMENT_REVIEW',
        paymentStatus: 'CLAIMED',
        bankTransfer: null,
      ),
      headers: Headers.fromMap(headers ?? {}),
      requestOptions: RequestOptions(path: '/'),
    );

    test('POSTs to …/payment/claim with the id encoded, and sends NO body '
        '(the buyer asserts nothing — A12-D1)', () async {
      stubPost(() async => claimed());

      await dataSource.claimOrderPayment(_orderId);

      final captured = verify(
        () => dio.post<Map<String, dynamic>>(
          captureAny(),
          data: captureAny(named: 'data'),
        ),
      ).captured;
      expect(captured[0], '/api/v1/orders/$_orderId/payment/claim');
      expect(captured[1], isNull);
      verifyNever(() => dio.get<Map<String, dynamic>>(any()));
    });

    test('🔴 a crafted id cannot add segments or a query to the claim '
        'either', () async {
      stubPost(() async => claimed());
      await dataSource.claimOrderPayment('../x?y=1');
      final path =
          verify(
                () => dio.post<Map<String, dynamic>>(
                  captureAny(),
                  data: any(named: 'data'),
                ),
              ).captured.single
              as String;
      expect(path, '/api/v1/orders/..%2Fx%3Fy%3D1/payment/claim');
      expect(Uri.parse(path).hasQuery, isFalse);
    });

    test('the answer is parsed like the GET: payment_status, no account, and '
        'the Date header is the server clock', () async {
      stubPost(
        () async => claimed(
          headers: {
            'date': ['Fri, 25 Dec 2026 12:31:00 GMT'],
          },
        ),
      );
      final model = await dataSource.claimOrderPayment(_orderId);
      expect(model.status, 'PAYMENT_REVIEW');
      expect(model.paymentStatus, 'CLAIMED');
      expect(model.bankTransfer, isNull);
      expect(model.serverReceivedAt, DateTime.utc(2026, 12, 25, 12, 31));
    });

    for (final entry in {
      404: 'ORDER_NOT_FOUND',
      409: 'ORDER_TRANSITION_NOT_ALLOWED',
      429: 'PAYMENT_CLAIM_RATE_LIMITED',
    }.entries) {
      test('${entry.key} keeps its code ${entry.value}', () {
        stubPostThrow(
          _dioError(
            entry.key,
            data: {
              'error_code': entry.value,
              'message': 'ข้อความจากร้าน',
              'details': null,
            },
          ),
        );
        expect(
          () => dataSource.claimOrderPayment(_orderId),
          throwsA(
            isA<OrderException>().having((e) => e.code, 'code', entry.value),
          ),
        );
      });
    }

    test('🔴 L-2: an HTTP 429 with NO error envelope (a proxy, a gateway) is '
        'still the claim\'s "too many presses" — the code the screen matches '
        'on — and on the GET it stays unknown', () async {
      stubPostThrow(_dioError(429, data: '<html>slow down</html>'));
      Object? caught;
      try {
        await dataSource.claimOrderPayment(_orderId);
      } catch (e) {
        caught = e;
      }
      expect(isPaymentClaimRateLimited(caught), isTrue);
      expect((caught as OrderException).code, 'PAYMENT_CLAIM_RATE_LIMITED');

      // …and the same bare 429 on the GET is NOT the claim's code.
      stubThrow(_dioError(429, data: '<html>slow down</html>'));
      Object? onGet;
      try {
        await dataSource.getOrderPayment(_orderId);
      } catch (e) {
        onGet = e;
      }
      expect((onGet as OrderException).code, 'unknown_error');
      expect(isPaymentClaimRateLimited(onGet), isFalse);
    });

    test('🔴 AC-8: a `details` row echoing the account never reaches the '
        'exception on the claim path either', () async {
      stubPostThrow(
        _dioError(
          409,
          data: {
            'error_code': 'ORDER_TRANSITION_NOT_ALLOWED',
            'message': 'เปลี่ยนสถานะไม่ได้',
            'details': [
              {'field': 'bank_transfer', 'message': bankSetA.accountNo},
            ],
          },
        ),
      );
      Object? caught;
      try {
        await dataSource.claimOrderPayment(_orderId);
      } catch (e) {
        caught = e;
      }
      final e = caught as OrderException;
      expect(e.debugDetail, isNull);
      expect('$e', isNot(contains(bankSetA.accountNo)));
      expect(e.validationFields, isEmpty);
    });

    test('no response -> network_error; non-envelope 5xx -> server_error', () {
      stubPostThrow(
        DioException.connectionError(
          requestOptions: RequestOptions(path: '/'),
          reason: 'refused',
        ),
      );
      expect(
        () => dataSource.claimOrderPayment(_orderId),
        throwsA(
          isA<OrderException>().having((e) => e.code, 'code', 'network_error'),
        ),
      );
      stubPostThrow(_dioError(502, data: '<html>bad gateway</html>'));
      expect(
        () => dataSource.claimOrderPayment(_orderId),
        throwsA(
          isA<OrderException>().having((e) => e.code, 'code', 'server_error'),
        ),
      );
    });

    test('a 200 body that does not parse -> the fixed code, no error text', () {
      stubPost(
        () async => Response(
          data: {...orderPaymentJson(), 'total_amount': 1},
          requestOptions: RequestOptions(path: '/'),
        ),
      );
      expect(
        () => dataSource.claimOrderPayment(_orderId),
        throwsA(
          isA<OrderException>().having(
            (e) => e.code,
            'code',
            'payment_remote_guard_unexpected',
          ),
        ),
      );
    });
  });
}
