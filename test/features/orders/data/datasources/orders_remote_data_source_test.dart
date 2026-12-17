import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:posternung/core/error/order_exception.dart';
import 'package:posternung/features/orders/data/datasources/orders_remote_data_source.dart';

import '../../../../support/orders_fixtures.dart';

class _MockDio extends Mock implements Dio {}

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
  late OrdersRemoteDataSourceImpl dataSource;

  setUp(() {
    dio = _MockDio();
    dataSource = OrdersRemoteDataSourceImpl(dio);
  });

  Future<Response<Map<String, dynamic>>> okPage() async => Response(
    data: {
      'items': [orderListItemJson()],
      'total': 1,
      'limit': 100,
      'offset': 0,
    },
    requestOptions: RequestOptions(path: '/'),
  );

  test('GETs /api/v1/orders with limit and offset — and nothing that names '
      'a user', () async {
    when(
      () => dio.get<Map<String, dynamic>>(
        any(),
        queryParameters: any(named: 'queryParameters'),
      ),
    ).thenAnswer((_) => okPage());

    final result = await dataSource.listMyOrders(limit: 100, offset: 0);

    expect(result.items.single.orderNo, 'PN-261216-0001');
    final captured = verify(
      () => dio.get<Map<String, dynamic>>(
        captureAny(),
        queryParameters: captureAny(named: 'queryParameters'),
      ),
    ).captured;
    expect(captured[0], '/api/v1/orders');
    expect(captured[1], {'limit': 100, 'offset': 0});
  });

  group('error mapping — nothing Dio escapes', () {
    void stubThrow(Object error) => when(
      () => dio.get<Map<String, dynamic>>(
        any(),
        queryParameters: any(named: 'queryParameters'),
      ),
    ).thenThrow(error);

    test('envelope -> OrderException with the backend code and message', () {
      stubThrow(
        _dioError(
          422,
          data: {
            'error_code': 'VALIDATION_ERROR',
            'message': 'ข้อมูลไม่ถูกต้อง',
            'details': [
              {'field': 'query.limit', 'message': 'too big'},
            ],
          },
        ),
      );
      expect(
        () => dataSource.listMyOrders(limit: 100, offset: 0),
        throwsA(
          isA<OrderException>()
              .having((e) => e.code, 'code', 'VALIDATION_ERROR')
              .having((e) => e.displayMessage, 'msg', 'ข้อมูลไม่ถูกต้อง'),
        ),
      );
    });

    test('no response -> network_error', () {
      stubThrow(
        DioException.connectionError(
          requestOptions: RequestOptions(path: '/'),
          reason: 'refused',
        ),
      );
      expect(
        () => dataSource.listMyOrders(limit: 100, offset: 0),
        throwsA(
          isA<OrderException>()
              .having((e) => e.code, 'code', 'network_error')
              .having((e) => e.displayMessage, 'msg', isNull),
        ),
      );
    });

    test('non-envelope 5xx -> server_error', () {
      stubThrow(_dioError(502, data: '<html>bad gateway</html>'));
      expect(
        () => dataSource.listMyOrders(limit: 100, offset: 0),
        throwsA(
          isA<OrderException>().having((e) => e.code, 'code', 'server_error'),
        ),
      );
    });

    test('non-envelope 4xx -> unknown_error', () {
      stubThrow(_dioError(404, data: 'nope'));
      expect(
        () => dataSource.listMyOrders(limit: 100, offset: 0),
        throwsA(
          isA<OrderException>().having((e) => e.code, 'code', 'unknown_error'),
        ),
      );
    });

    test('a success body that cannot be parsed -> fixed guard code', () {
      when(
        () => dio.get<Map<String, dynamic>>(
          any(),
          queryParameters: any(named: 'queryParameters'),
        ),
      ).thenAnswer(
        (_) async => Response(
          data: {'items': 'not a list'},
          requestOptions: RequestOptions(path: '/'),
        ),
      );
      expect(
        () => dataSource.listMyOrders(limit: 100, offset: 0),
        throwsA(
          isA<OrderException>().having(
            (e) => e.code,
            'code',
            'orders_remote_guard_unexpected',
          ),
        ),
      );
    });
  });
}
