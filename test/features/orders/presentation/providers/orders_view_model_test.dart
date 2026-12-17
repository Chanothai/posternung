import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:posternung/core/error/order_exception.dart';
import 'package:posternung/features/orders/domain/entities/paginated_orders.dart';
import 'package:posternung/features/orders/domain/repositories/orders_repository.dart';
import 'package:posternung/features/orders/presentation/providers/orders_providers.dart';
import 'package:posternung/features/orders/presentation/providers/orders_view_model.dart';

import '../../../../support/orders_fixtures.dart';

class _MockRepository extends Mock implements OrdersRepository {}

void main() {
  late _MockRepository repository;
  late ProviderContainer container;

  PaginatedOrders pageOf(int n) => PaginatedOrders(
    items: [for (var i = 0; i < n; i++) orderSummaryFixture(orderNo: 'PN-$i')],
    total: n,
    limit: 100,
    offset: 0,
  );

  void stub(Future<PaginatedOrders> Function() answer) => when(
    () => repository.listMyOrders(
      limit: any(named: 'limit'),
      offset: any(named: 'offset'),
    ),
  ).thenAnswer((_) => answer());

  /// `ordersViewModelProvider` is `autoDispose` — hold it open the way a
  /// mounted screen does.
  void keepAlive() => container.listen(ordersViewModelProvider, (_, _) {});

  setUp(() {
    repository = _MockRepository();
    container = ProviderContainer(
      overrides: [ordersRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
  });

  test('starts loading, then holds the data', () async {
    final completer = Completer<PaginatedOrders>();
    stub(() => completer.future);

    final sub = container.listen(ordersViewModelProvider, (_, _) {});
    expect(sub.read().isLoading, isTrue);

    completer.complete(pageOf(2));
    final page = await container.read(ordersViewModelProvider.future);
    expect(page.items.length, 2);
    expect(sub.read().hasValue, isTrue);
  });

  test('empty list is data, not an error', () async {
    stub(() async => pageOf(0));
    keepAlive();
    final page = await container.read(ordersViewModelProvider.future);
    expect(page.items, isEmpty);
    expect(container.read(ordersViewModelProvider).hasError, isFalse);
  });

  test('a failure is an AsyncError carrying the OrderException — and the '
      'request is made once (no automatic retry)', () async {
    stub(() async => throw const OrderException(code: 'network_error'));
    keepAlive();

    await expectLater(
      container.read(ordersViewModelProvider.future),
      throwsA(isA<OrderException>()),
    );
    await Future<void>.delayed(const Duration(milliseconds: 300));

    final state = container.read(ordersViewModelProvider);
    expect(state.hasError, isTrue);
    expect((state.error as OrderException).code, 'network_error');
    verify(
      () => repository.listMyOrders(
        limit: any(named: 'limit'),
        offset: any(named: 'offset'),
      ),
    ).called(1);
  });

  test('a first load that fails has no value to keep', () async {
    stub(() async => throw const OrderException(code: 'server_error'));
    keepAlive();
    await expectLater(
      container.read(ordersViewModelProvider.future),
      throwsA(isA<OrderException>()),
    );
    expect(container.read(ordersViewModelProvider).hasValue, isFalse);
  });

  test('refresh replaces the data without going through loading', () async {
    var calls = 0;
    stub(() async => pageOf(++calls));
    keepAlive();
    await container.read(ordersViewModelProvider.future);

    final seen = <bool>[];
    container.listen(
      ordersViewModelProvider,
      (_, next) => seen.add(next.isLoading),
    );
    await container.read(ordersViewModelProvider.notifier).refresh();

    expect(
      container.read(ordersViewModelProvider).requireValue.items.length,
      2,
    );
    expect(seen, isNot(contains(true)));
  });

  test('refresh that fails keeps the previous list under the error; retry '
      'recovers via loading', () async {
    var fail = false;
    stub(() async {
      if (fail) throw const OrderException(code: 'server_error');
      return pageOf(1);
    });
    keepAlive();
    await container.read(ordersViewModelProvider.future);

    fail = true;
    await container.read(ordersViewModelProvider.notifier).refresh();
    final failed = container.read(ordersViewModelProvider);
    expect(failed.hasError, isTrue);
    // The list that was on screen is still there under the error.
    expect(failed.hasValue, isTrue);
    expect(failed.requireValue.items.length, 1);

    fail = false;
    final seen = <bool>[];
    container.listen(
      ordersViewModelProvider,
      (_, next) => seen.add(next.isLoading),
    );
    await container.read(ordersViewModelProvider.notifier).retry();

    expect(seen, contains(true));
    expect(
      container.read(ordersViewModelProvider).requireValue.items.length,
      1,
    );
  });
}
