import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:posternung/core/error/order_exception.dart';
import 'package:posternung/features/orders/data/datasources/orders_remote_data_source.dart';
import 'package:posternung/features/orders/data/models/paginated_orders_model.dart';
import 'package:posternung/features/orders/data/repositories/orders_repository_impl.dart';

import '../../../../support/orders_fixtures.dart';

class _MockDataSource extends Mock implements OrdersRemoteDataSource {}

void main() {
  late _MockDataSource dataSource;
  late OrdersRepositoryImpl repository;

  setUp(() {
    dataSource = _MockDataSource();
    repository = OrdersRepositoryImpl(dataSource);
  });

  test('converts the model to entities and forwards limit/offset', () async {
    when(() => dataSource.listMyOrders(limit: 100, offset: 0)).thenAnswer(
      (_) async => PaginatedOrdersModel.fromJson({
        'items': [orderListItemJson()],
        'total': 1,
        'limit': 100,
        'offset': 0,
      }),
    );

    final page = await repository.listMyOrders(limit: 100, offset: 0);

    expect(page.items.single.orderNo, 'PN-261216-0001');
    expect(page.total, 1);
  });

  test('an OrderException from the datasource passes through unchanged', () {
    const original = OrderException(code: 'network_error');
    when(
      () => dataSource.listMyOrders(
        limit: any(named: 'limit'),
        offset: any(named: 'offset'),
      ),
    ).thenThrow(original);

    expect(
      () => repository.listMyOrders(limit: 100, offset: 0),
      throwsA(same(original)),
    );
  });

  test('any other throwable becomes an OrderException with a fixed code', () {
    when(
      () => dataSource.listMyOrders(
        limit: any(named: 'limit'),
        offset: any(named: 'offset'),
      ),
    ).thenThrow(StateError('boom'));

    expect(
      () => repository.listMyOrders(limit: 100, offset: 0),
      throwsA(
        isA<OrderException>()
            .having((e) => e.code, 'code', 'orders_repo_list_unexpected')
            .having((e) => e.displayMessage, 'msg', isNull),
      ),
    );
  });
}
