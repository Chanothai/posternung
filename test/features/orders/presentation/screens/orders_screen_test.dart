import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:posternung/core/catalog/order_status.dart';
import 'package:posternung/core/error/order_exception.dart';
import 'package:posternung/core/strings/app_strings.dart';
import 'package:posternung/features/orders/domain/entities/paginated_orders.dart';
import 'package:posternung/features/orders/domain/repositories/orders_repository.dart';
import 'package:posternung/features/orders/presentation/providers/orders_providers.dart';
import 'package:posternung/features/orders/presentation/screens/orders_screen.dart';
import 'package:posternung/features/orders/presentation/widgets/order_card.dart';

import '../../../../support/clipboard_probe.dart';
import '../../../../support/orders_fixtures.dart';
import '../../../../support/router_harness.dart';

class _MockRepository extends Mock implements OrdersRepository {}

void main() {
  late _MockRepository repository;

  setUp(() => repository = _MockRepository());

  void stub(Future<PaginatedOrders> Function() answer) => when(
    () => repository.listMyOrders(
      limit: any(named: 'limit'),
      offset: any(named: 'offset'),
    ),
  ).thenAnswer((_) => answer());

  Future<void> pump(WidgetTester tester, {bool settle = true}) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [ordersRepositoryProvider.overrideWithValue(repository)],
        child: routedApp(routes: routesHosting(const OrdersScreen())),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  testWidgets('loading: a spinner, and no list yet', (tester) async {
    final completer = Completer<PaginatedOrders>();
    stub(() => completer.future);

    await pump(tester, settle: false);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(OrderCard), findsNothing);
    completer.complete(
      const PaginatedOrders(items: [], total: 0, limit: 100, offset: 0),
    );
    await tester.pumpAndSettle();
  });

  testWidgets('data: one card per order, newest first as given', (
    tester,
  ) async {
    stub(
      () async => PaginatedOrders(
        items: [
          orderSummaryFixture(orderNo: 'PN-261216-0002'),
          orderSummaryFixture(
            orderNo: 'PN-261216-0001',
            status: OrderStatus.shipped,
          ),
        ],
        total: 2,
        limit: 100,
        offset: 0,
      ),
    );
    await pump(tester);

    expect(find.byType(OrderCard), findsNWidgets(2));
    final first = tester.getTopLeft(find.text('PN-261216-0002')).dy;
    final second = tester.getTopLeft(find.text('PN-261216-0001')).dy;
    expect(first, lessThan(second));
    expect(find.textContaining(AppStrings.ordersTruncatedPrefix), findsNothing);
  });

  testWidgets('empty: the empty message, no cards', (tester) async {
    stub(
      () async =>
          const PaginatedOrders(items: [], total: 0, limit: 100, offset: 0),
    );
    await pump(tester);

    expect(find.text(AppStrings.ordersEmptyTitle), findsOneWidget);
    expect(find.byType(OrderCard), findsNothing);
  });

  testWidgets('error: message + retry; retry fetches again and recovers', (
    tester,
  ) async {
    var fail = true;
    stub(() async {
      if (fail) throw const OrderException(code: 'network_error');
      return PaginatedOrders(
        items: [orderSummaryFixture()],
        total: 1,
        limit: 100,
        offset: 0,
      );
    });
    await pump(tester);

    expect(find.text(AppStrings.ordersErrorTitle), findsOneWidget);
    expect(find.text(AppStrings.authErrorNetwork), findsOneWidget);
    expect(find.byType(OrderCard), findsNothing);

    fail = false;
    await tester.tap(find.text(AppStrings.ordersErrorRetryCta));
    await tester.pumpAndSettle();

    expect(find.byType(OrderCard), findsOneWidget);
    expect(find.text(AppStrings.ordersErrorTitle), findsNothing);
  });

  testWidgets('a non-OrderException failure still shows the generic Thai '
      'fallback — no raw error text', (tester) async {
    stub(() async => throw StateError('secret internals'));
    await pump(tester);

    expect(find.text(AppStrings.ordersErrorBody), findsOneWidget);
    expect(find.textContaining('secret'), findsNothing);
  });

  testWidgets('pull-to-refresh fetches again', (tester) async {
    stub(
      () async => PaginatedOrders(
        items: [orderSummaryFixture()],
        total: 1,
        limit: 100,
        offset: 0,
      ),
    );
    await pump(tester);

    await tester.fling(find.byType(OrderCard), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    verify(
      () => repository.listMyOrders(
        limit: any(named: 'limit'),
        offset: any(named: 'offset'),
      ),
    ).called(2);
  });

  testWidgets('pull-to-refresh that fails keeps the list on screen and says '
      'so in a SnackBar — not the error page', (tester) async {
    var fail = false;
    stub(() async {
      if (fail) throw const OrderException(code: 'network_error');
      return PaginatedOrders(
        items: [orderSummaryFixture(orderNo: 'PN-KEEP')],
        total: 1,
        limit: 100,
        offset: 0,
      );
    });
    await pump(tester);
    expect(find.text('PN-KEEP'), findsOneWidget);

    fail = true;
    await tester.fling(find.byType(OrderCard), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(find.text('PN-KEEP'), findsOneWidget);
    expect(find.byType(OrderCard), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(SnackBar),
        matching: find.text(AppStrings.ordersErrorTitle),
      ),
      findsOneWidget,
    );
    // The error *page* — its retry button and body — is not shown.
    expect(find.text(AppStrings.ordersErrorRetryCta), findsNothing);
    expect(find.text(AppStrings.authErrorNetwork), findsNothing);
  });

  testWidgets('a first load that fails (nothing to keep) is still the '
      'error page, with no SnackBar', (tester) async {
    stub(() async => throw const OrderException(code: 'network_error'));
    await pump(tester);

    expect(find.text(AppStrings.ordersErrorRetryCta), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('total > items.length: says it shows the latest N of M', (
    tester,
  ) async {
    stub(
      () async => PaginatedOrders(
        items: [orderSummaryFixture()],
        total: 130,
        limit: 100,
        offset: 0,
      ),
    );
    await pump(tester);

    await tester.scrollUntilVisible(
      find.text(
        '${AppStrings.ordersTruncatedPrefix}1'
        '${AppStrings.ordersTruncatedMiddle}130'
        '${AppStrings.ordersTruncatedSuffix}',
      ),
      100,
    );
  });

  group('AC-4 support notice — LINE @frameshine as text + copy', () {
    for (final scenario in <String, Future<PaginatedOrders> Function()>{
      'with orders': () async => PaginatedOrders(
        items: [orderSummaryFixture()],
        total: 1,
        limit: 100,
        offset: 0,
      ),
      'empty': () async =>
          const PaginatedOrders(items: [], total: 0, limit: 100, offset: 0),
      'on error': () async => throw const OrderException(code: 'server_error'),
    }.entries) {
      testWidgets(scenario.key, (tester) async {
        stub(scenario.value);
        await pump(tester);
        expect(find.text(AppStrings.ordersSupportNotice), findsOneWidget);
        expect(find.textContaining('@frameshine'), findsWidgets);
        expect(
          find.byTooltip(AppStrings.ordersCopyLineTooltip),
          findsOneWidget,
        );
      });
    }

    testWidgets('copying puts exactly "@frameshine" on the clipboard', (
      tester,
    ) async {
      final probe = ClipboardProbe(tester);
      stub(
        () async =>
            const PaginatedOrders(items: [], total: 0, limit: 100, offset: 0),
      );
      await pump(tester);

      await tester.tap(find.byTooltip(AppStrings.ordersCopyLineTooltip));
      await tester.pump();

      expect(probe.copied, ['@frameshine']);
      expect(find.text(AppStrings.ordersCopyLineDone), findsOneWidget);
    });
  });

  testWidgets('closed world on the whole screen: no report/received buttons '
      'and no detail navigation — the only button is "ไปชำระเงิน", one per '
      'order still waiting for payment', (tester) async {
    stub(
      () async => PaginatedOrders(
        items: [
          orderSummaryFixture(status: OrderStatus.shipped, trackingNo: 'K1'),
          orderSummaryFixture(isPaymentOverdue: true),
          orderSummaryFixture(status: OrderStatus.disputed),
          orderSummaryFixture(status: OrderStatus.paymentReview),
          orderSummaryFixture(),
        ],
        total: 5,
        limit: 100,
        offset: 0,
      ),
    );
    // Tall enough that the lazy list builds every card.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 4000);
    addTearDown(tester.view.reset);
    await pump(tester);

    expect(find.byType(OrderCard), findsNWidgets(5));
    expect(find.textContaining('แจ้งปัญหา'), findsNothing);
    // The 7-day notice itself says "หลังได้รับสินค้า" (ADR-0038 A1-D3) — it is
    // text, not an action; any OTHER text with the phrase is still caught.
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Text &&
            (w.data ?? '').contains('ได้รับสินค้า') &&
            w.data != AppStrings.ordersShippedProblemNote,
      ),
      findsNothing,
    );
    expect(find.byType(FilledButton), findsNothing);
    expect(find.byType(OutlinedButton), findsNothing);
    expect(find.byType(TextButton), findsNothing);
    // overdue + waiting = two orders with the way in; the other three have
    // none.
    expect(find.byType(ElevatedButton), findsNWidgets(2));
    expect(find.text(AppStrings.paymentEntryCta), findsNWidgets(2));
  });
}
