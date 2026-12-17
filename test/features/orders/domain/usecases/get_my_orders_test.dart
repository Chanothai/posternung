import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:posternung/features/orders/domain/entities/paginated_orders.dart';
import 'package:posternung/features/orders/domain/repositories/orders_repository.dart';
import 'package:posternung/features/orders/domain/usecases/get_my_orders.dart';

class _MockRepository extends Mock implements OrdersRepository {}

void main() {
  test('asks the repository for the contract-maximum page, offset 0', () async {
    final repository = _MockRepository();
    const page = PaginatedOrders(items: [], total: 0, limit: 100, offset: 0);
    when(
      () => repository.listMyOrders(limit: 100, offset: 0),
    ).thenAnswer((_) async => page);

    final result = await GetMyOrders(repository)();

    expect(result, same(page));
    verify(() => repository.listMyOrders(limit: 100, offset: 0)).called(1);
    expect(GetMyOrders.pageSize, 100);
  });
}
