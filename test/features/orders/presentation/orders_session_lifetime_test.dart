import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:posternung/core/router/app_routes.dart';
import 'package:posternung/features/auth/domain/entities/auth_user.dart';
import 'package:posternung/features/auth/presentation/providers/auth_providers.dart';
import 'package:posternung/features/auth/presentation/providers/backend_session_provider.dart';
import 'package:posternung/features/auth/presentation/screens/login_screen.dart';
import 'package:posternung/features/orders/domain/entities/paginated_orders.dart';
import 'package:posternung/features/orders/domain/repositories/orders_repository.dart';
import 'package:posternung/features/orders/presentation/providers/orders_providers.dart';
import 'package:posternung/features/orders/presentation/widgets/order_card.dart';
import 'package:posternung/features/poster/domain/entities/paginated_posters.dart';
import 'package:posternung/features/poster/domain/repositories/poster_repository.dart';
import 'package:posternung/features/poster/presentation/providers/poster_providers.dart';

import '../../../support/orders_fixtures.dart';
import '../../../support/router_harness.dart';

// Through the app's real router (`routerProvider`), real `AuthGate`, real
// `OrdersScreen` — only the repositories and the session's *answer* are
// faked. These pin how long the orders list lives (a plain, non-autoDispose
// provider outlives the screen and the session).

class _MockOrdersRepository extends Mock implements OrdersRepository {}

class _MockPosterRepository extends Mock implements PosterRepository {}

class _NoopAuthViewModel extends AuthViewModel {
  @override
  FutureOr<void> build() {}
}

/// A backend session the test can flip: `state = AsyncData(user)`.
class _Session extends BackendSessionNotifier {
  @override
  Future<AuthUser?> build() async => const AuthUser(uid: 'user-a');
}

void main() {
  late _MockOrdersRepository orders;
  var fetches = 0;
  late _MockPosterRepository posterRepo;

  setUp(() {
    fetches = 0;
    orders = _MockOrdersRepository();
    final posters = posterRepo = _MockPosterRepository();
    when(
      () => posters.listPosters(
        limit: any(named: 'limit'),
        offset: any(named: 'offset'),
      ),
    ).thenAnswer(
      (_) async =>
          const PaginatedPosters(items: [], total: 0, limit: 20, offset: 0),
    );
  });

  PaginatedOrders pageOf(List<String> orderNos) => PaginatedOrders(
    items: [for (final no in orderNos) orderSummaryFixture(orderNo: no)],
    total: orderNos.length,
    limit: 100,
    offset: 0,
  );

  // Counted by hand: mocktail's `verify` only counts calls it has not
  // already verified, so asking twice in one test gives a wrong number.
  int fetchCount() => fetches;

  void stubOrders(Future<PaginatedOrders> Function() answer) =>
      when(
        () => orders.listMyOrders(
          limit: any(named: 'limit'),
          offset: any(named: 'offset'),
        ),
      ).thenAnswer((_) {
        fetches++;
        return answer();
      });

  Future<(GoRouter, ProviderContainer)> pumpApp(WidgetTester tester) async {
    late GoRouter router;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authViewModelProvider.overrideWith(_NoopAuthViewModel.new),
          backendSessionProvider.overrideWith(_Session.new),
          posterRepositoryProvider.overrideWithValue(posterRepo),
          ordersRepositoryProvider.overrideWithValue(orders),
        ],
        child: appWithRealRouter(onRouter: (r) => router = r),
      ),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    return (router, container);
  }

  testWidgets('user B signing in on the same process never sees user A\'s '
      'orders, and the list is fetched again for B', (tester) async {
    // The backend answers per signed-in user.
    var current = 'A';
    stubOrders(
      () async => current == 'A' ? pageOf(['PN-OF-A']) : pageOf(['PN-OF-B']),
    );
    final (router, container) = await pumpApp(tester);

    router.go(AppRoutes.ordersPath);
    await tester.pumpAndSettle();
    expect(find.text('PN-OF-A'), findsOneWidget);
    expect(fetchCount(), 1);

    // A signs out: the gate swaps the tab for the login screen.
    container.read(backendSessionProvider.notifier).state = const AsyncData(
      null,
    );
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(OrderCard), findsNothing);

    // B signs in; same process, same router, still on /orders.
    current = 'B';
    container.read(backendSessionProvider.notifier).state = const AsyncData(
      AuthUser(uid: 'user-b'),
    );
    await tester.pumpAndSettle();

    expect(find.text('PN-OF-B'), findsOneWidget);
    expect(find.text('PN-OF-A'), findsNothing);
    expect(fetchCount(), 2);
  });

  testWidgets('an order placed while the tab was away shows up when the '
      'buyer comes back — an empty list is not remembered', (tester) async {
    var placed = false;
    stubOrders(() async => placed ? pageOf(['PN-NEW']) : pageOf([]));
    final (router, _) = await pumpApp(tester);

    router.go(AppRoutes.ordersPath);
    await tester.pumpAndSettle();
    expect(find.byType(OrderCard), findsNothing);
    expect(fetchCount(), 1);

    router.go(AppRoutes.homePath);
    await tester.pumpAndSettle();
    expect(find.byType(OrderCard), findsNothing);

    placed = true;
    router.go(AppRoutes.ordersPath);
    await tester.pumpAndSettle();

    expect(find.text('PN-NEW'), findsOneWidget);
    expect(fetchCount(), 2);
  });
}
