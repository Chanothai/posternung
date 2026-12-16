import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:posternung/core/router/app_routes.dart';
import 'package:posternung/core/strings/app_strings.dart';
import 'package:posternung/features/auth/domain/entities/auth_user.dart';
import 'package:posternung/features/auth/presentation/providers/auth_providers.dart';
import 'package:posternung/features/auth/presentation/providers/backend_session_provider.dart';
import 'package:posternung/features/orders/domain/entities/paginated_orders.dart';
import 'package:posternung/features/orders/domain/repositories/orders_repository.dart';
import 'package:posternung/features/orders/presentation/providers/orders_providers.dart';
import 'package:posternung/features/orders/presentation/widgets/order_card.dart';
import 'package:posternung/features/poster/domain/entities/paginated_posters.dart';
import 'package:posternung/features/poster/domain/repositories/poster_repository.dart';
import 'package:posternung/features/poster/presentation/providers/poster_providers.dart';

import '../../../support/orders_fixtures.dart';
import '../../../support/router_harness.dart';

// A refresh / retry still in flight when the buyer leaves the tab: the
// autoDispose provider is gone by the time the answer arrives, and writing
// `state` then throws `UnmountedRefException`. Through the real router, as
// in `orders_session_lifetime_test.dart`.

class _MockOrdersRepository extends Mock implements OrdersRepository {}

class _MockPosterRepository extends Mock implements PosterRepository {}

class _NoopAuthViewModel extends AuthViewModel {
  @override
  FutureOr<void> build() {}
}

class _Session extends BackendSessionNotifier {
  @override
  Future<AuthUser?> build() async => const AuthUser(uid: 'user-a');
}

void main() {
  late _MockOrdersRepository orders;
  late _MockPosterRepository posters;
  var fetches = 0;

  setUp(() {
    orders = _MockOrdersRepository();
    posters = _MockPosterRepository();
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

  /// The n-th call gets `answers[n]`; the last answer repeats.
  void stubOrders(List<Future<PaginatedOrders> Function()> answers) {
    var call = 0;
    fetches = 0;
    when(
      () => orders.listMyOrders(
        limit: any(named: 'limit'),
        offset: any(named: 'offset'),
      ),
    ).thenAnswer((_) {
      final answer = answers[call < answers.length ? call : answers.length - 1];
      call++;
      fetches++;
      return answer();
    });
  }

  Future<GoRouter> pumpApp(WidgetTester tester) async {
    late GoRouter router;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authViewModelProvider.overrideWith(_NoopAuthViewModel.new),
          backendSessionProvider.overrideWith(_Session.new),
          posterRepositoryProvider.overrideWithValue(posters),
          ordersRepositoryProvider.overrideWithValue(orders),
        ],
        child: appWithRealRouter(onRouter: (r) => router = r),
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  Future<void> leaveTab(WidgetTester tester, GoRouter router) async {
    router.go(AppRoutes.homePath);
    await tester.pumpAndSettle();
    expect(find.byType(OrderCard), findsNothing);
  }

  group('pull-to-refresh still in flight when the buyer switches tab', () {
    for (final succeeds in [true, false]) {
      testWidgets(
        'the answer arrives ${succeeds ? 'as a list' : 'as an error'} -> '
        'nothing is thrown',
        (tester) async {
          final pending = Completer<PaginatedOrders>();
          stubOrders([
            () async => pageOf(['PN-1']),
            () => pending.future,
          ]);
          final router = await pumpApp(tester);
          router.go(AppRoutes.ordersPath);
          await tester.pumpAndSettle();
          expect(find.text('PN-1'), findsOneWidget);

          // The buyer pulls down; the second fetch hangs.
          await tester.fling(
            find.byType(OrderCard),
            const Offset(0, 400),
            1000,
          );
          for (var i = 0; i < 20; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(fetches, 2, reason: 'the pull must have started a refresh');

          await leaveTab(tester, router);

          if (succeeds) {
            pending.complete(pageOf(['PN-2']));
          } else {
            pending.completeError(Exception('boom'));
          }
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
        },
      );
    }
  });

  group('retry still in flight when the buyer switches tab', () {
    for (final succeeds in [true, false]) {
      testWidgets(
        'the answer arrives ${succeeds ? 'as a list' : 'as an error'} -> '
        'nothing is thrown',
        (tester) async {
          final pending = Completer<PaginatedOrders>();
          stubOrders([
            () async => throw Exception('first load fails'),
            () => pending.future,
          ]);
          final router = await pumpApp(tester);
          router.go(AppRoutes.ordersPath);
          await tester.pumpAndSettle();
          expect(find.text(AppStrings.ordersErrorRetryCta), findsOneWidget);

          await tester.tap(find.text(AppStrings.ordersErrorRetryCta));
          await tester.pump();
          expect(find.byType(CircularProgressIndicator), findsOneWidget);

          router.go(AppRoutes.homePath);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));

          if (succeeds) {
            pending.complete(pageOf(['PN-2']));
          } else {
            pending.completeError(Exception('boom'));
          }
          await tester.pumpAndSettle();

          expect(find.byType(OrderCard), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  });
}
