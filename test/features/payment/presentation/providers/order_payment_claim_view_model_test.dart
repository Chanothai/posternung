// SCR-08 C2 — the "ฉันโอนแล้ว" button's own state: ready · กำลังแจ้ง · failed,
// and what a successful claim does to the orders tab below the page.

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:posternung/core/error/order_exception.dart';
import 'package:posternung/features/orders/domain/entities/paginated_orders.dart';
import 'package:posternung/features/orders/domain/repositories/orders_repository.dart';
import 'package:posternung/features/orders/presentation/providers/orders_providers.dart';
import 'package:posternung/features/orders/presentation/providers/orders_view_model.dart';
import 'package:posternung/features/payment/domain/entities/order_payment.dart';
import 'package:posternung/features/payment/presentation/providers/order_payment_claim_view_model.dart';
import 'package:posternung/features/payment/presentation/providers/order_payment_view_model.dart';
import 'package:posternung/features/payment/presentation/providers/payment_providers.dart';
import 'package:posternung/features/payment/presentation/state/order_payment_claim_state.dart';

import '../../../../support/manual_stopwatch.dart';
import '../../../../support/payment_fixtures.dart';
import '../../../../support/payment_harness.dart';

class _MockOrdersRepository extends Mock implements OrdersRepository {}

void main() {
  late PaymentHarness harness;
  late _MockOrdersRepository orders;
  late ProviderContainer container;
  late ProviderSubscription<PaymentClaimState> claim;
  late int ordersCalls;

  setUp(() {
    harness = PaymentHarness();
    orders = _MockOrdersRepository();
    ordersCalls = 0;
    when(
      () => orders.listMyOrders(
        limit: any(named: 'limit'),
        offset: any(named: 'offset'),
      ),
    ).thenAnswer((_) async {
      ordersCalls++;
      return const PaginatedOrders(items: [], total: 0, limit: 100, offset: 0);
    });
    harness.answerWith(orderPaymentFixture());
  });

  Future<void> start() async {
    container = ProviderContainer(
      overrides: [
        paymentRepositoryProvider.overrideWithValue(harness.repository),
        paymentStopwatchFactoryProvider.overrideWithValue(
          () => ManualStopwatch(),
        ),
        ordersRepositoryProvider.overrideWithValue(orders),
      ],
    );
    addTearDown(container.dispose);
    container.listen(orderPaymentViewModelProvider('o1'), (_, _) {});
    claim = container.listen(
      orderPaymentClaimViewModelProvider('o1'),
      (_, _) {},
    );
    // The orders tab, open underneath.
    container.listen(ordersViewModelProvider, (_, _) {});
    await container.read(orderPaymentViewModelProvider('o1').future);
    await container.read(ordersViewModelProvider.future);
  }

  Future<void> submit() => container
      .read(orderPaymentClaimViewModelProvider('o1').notifier)
      .submit();

  int ordersLoads() => ordersCalls;

  test('starts ready', () async {
    await start();
    expect(claim.read(), isA<PaymentClaimIdle>());
  });

  test('🔴 "กำลังแจ้ง": submitting while the request is out, and a second '
      'press sends nothing', () async {
    final answer = Completer<OrderPayment>();
    harness.claimAnswer(() => answer.future);
    await start();

    final first = submit();
    expect(claim.read(), isA<PaymentClaimSubmitting>());
    final second = submit();
    final third = submit();
    expect(harness.claimCalls, 1);

    answer.complete(claimedFixture());
    await Future.wait([first, second, third]);
    expect(harness.claimCalls, 1);
    expect(claim.read(), isA<PaymentClaimIdle>());
  });

  test('🔴 a reload landing while the claim is out does not make the button '
      'ready again', () async {
    final answer = Completer<OrderPayment>();
    harness.claimAnswer(() => answer.future);
    await start();

    final pressing = submit();
    await container
        .read(orderPaymentViewModelProvider('o1').notifier)
        .refresh();
    expect(claim.read(), isA<PaymentClaimSubmitting>());

    answer.complete(claimedFixture());
    await pressing;
  });

  test('200: back to idle, and the orders tab is asked again', () async {
    harness.claimAnswerWith(claimedFixture());
    await start();
    final before = ordersLoads();

    await submit();
    await container.read(ordersViewModelProvider.future);

    expect(claim.read(), isA<PaymentClaimIdle>());
    expect(ordersLoads(), before + 1);
  });

  test('429: failed(rateLimited), pressable again, the orders tab is left '
      'alone', () async {
    harness.claimFails('PAYMENT_CLAIM_RATE_LIMITED');
    await start();
    final before = ordersLoads();

    await submit();
    // An `invalidate` is picked up on the next turn of the event loop; give
    // it the chance to reload before saying it did not.
    await Future<void>.delayed(Duration.zero);
    await container.read(ordersViewModelProvider.future);

    final state = claim.read();
    expect(state, isA<PaymentClaimFailed>());
    expect(
      (state as PaymentClaimFailed).failure,
      PaymentClaimFailure.rateLimited,
    );
    expect(ordersLoads(), before);
  });

  test('network / 5xx: failed(failed); the next press starts over from '
      '"submitting" and can succeed', () async {
    harness.claimFails('network_error');
    await start();
    await submit();
    expect(
      (claim.read() as PaymentClaimFailed).failure,
      PaymentClaimFailure.failed,
    );

    harness.claimAnswerWith(claimedFixture());
    final again = submit();
    expect(claim.read(), isA<PaymentClaimSubmitting>());
    await again;
    expect(claim.read(), isA<PaymentClaimIdle>());
  });

  test('🔴 M-2: 409, 404 and an outcome nobody knows (the network died; the '
      'server may have taken it) all reload the orders tab', () async {
    await start();

    for (final code in [
      'ORDER_TRANSITION_NOT_ALLOWED',
      'ORDER_NOT_FOUND',
      'network_error',
      'server_error',
    ]) {
      final before = ordersLoads();
      harness.claimFails(code);
      await submit();
      await container.read(ordersViewModelProvider.future);
      expect(ordersLoads(), before + 1, reason: code);
    }
  });

  test('409 and 404 end idle (the page itself shows the truth); a failure '
      'the buyer can retry ends failed', () async {
    await start();

    harness.claimFails('ORDER_TRANSITION_NOT_ALLOWED');
    await submit();
    expect(claim.read(), isA<PaymentClaimIdle>());

    harness.claimFails('ORDER_NOT_FOUND');
    await submit();
    expect(claim.read(), isA<PaymentClaimIdle>());

    harness.claimFails('network_error');
    await submit();
    expect(claim.read(), isA<PaymentClaimFailed>());
  });

  test('a failure carries no text from the server — the state is an enum, '
      'not a message', () async {
    harness.claimAnswer(
      () async => throw const OrderException(code: 'whatever'),
    );
    await start();
    await submit();
    expect(claim.read(), isA<PaymentClaimFailed>());
  });

  testWidgets('🔴 leaving the page right after pressing does not lose the '
      'result: the claim still lands and the orders tab below still reloads', (
    tester,
  ) async {
    final answer = Completer<OrderPayment>();
    harness.claimAnswer(() => answer.future);
    final mounted = ValueNotifier<bool>(true);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          paymentRepositoryProvider.overrideWithValue(harness.repository),
          paymentStopwatchFactoryProvider.overrideWithValue(
            () => ManualStopwatch(),
          ),
          ordersRepositoryProvider.overrideWithValue(orders),
        ],
        child: Column(
          children: [
            // The orders tab stays mounted underneath.
            Consumer(
              builder: (context, ref, _) {
                ref.watch(ordersViewModelProvider);
                return const SizedBox();
              },
            ),
            ValueListenableBuilder<bool>(
              valueListenable: mounted,
              builder: (context, on, _) => on
                  ? Consumer(
                      builder: (context, ref, _) {
                        ref.watch(orderPaymentViewModelProvider('o1'));
                        ref.watch(orderPaymentClaimViewModelProvider('o1'));
                        return const SizedBox();
                      },
                    )
                  : const SizedBox(),
            ),
          ],
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Column)),
    );
    final before = ordersCalls;

    final pressing = container
        .read(orderPaymentClaimViewModelProvider('o1').notifier)
        .submit();
    mounted.value = false; // the buyer leaves
    await tester.pump();
    await tester.pump();
    answer.complete(claimedFixture());
    await pressing;
    await tester.pump();
    await tester.pump();

    expect(harness.claimCalls, 1);
    expect(ordersCalls, before + 1);
  });

  testWidgets(
    '🔴 L-6 leaving the page right after pressing, a 429 is still read as '
    'a 429 (the payment view model\'s own keepAlive): the orders tab is left '
    'alone',
    (tester) async {
      final answer = Completer<OrderPayment>();
      harness.claimAnswer(() => answer.future);
      final mounted = ValueNotifier<bool>(true);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            paymentRepositoryProvider.overrideWithValue(harness.repository),
            paymentStopwatchFactoryProvider.overrideWithValue(
              () => ManualStopwatch(),
            ),
            ordersRepositoryProvider.overrideWithValue(orders),
          ],
          child: Column(
            children: [
              // The orders tab stays mounted underneath.
              Consumer(
                builder: (context, ref, _) {
                  ref.watch(ordersViewModelProvider);
                  return const SizedBox();
                },
              ),
              ValueListenableBuilder<bool>(
                valueListenable: mounted,
                builder: (context, on, _) => on
                    ? Consumer(
                        builder: (context, ref, _) {
                          ref.watch(orderPaymentViewModelProvider('o1'));
                          ref.watch(orderPaymentClaimViewModelProvider('o1'));
                          return const SizedBox();
                        },
                      )
                    : const SizedBox(),
              ),
            ],
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(Column)),
      );
      final before = ordersCalls;

      final pressing = container
          .read(orderPaymentClaimViewModelProvider('o1').notifier)
          .submit();
      mounted.value = false; // the buyer leaves
      await tester.pump();
      await tester.pump();
      answer.completeError(
        const OrderException(code: 'PAYMENT_CLAIM_RATE_LIMITED'),
      );
      await pressing;
      await tester.pump();
      await tester.pump();

      expect(harness.claimCalls, 1);
      expect(
        ordersCalls,
        before,
        reason: 'a 429 changed nothing; the orders tab was reloaded anyway',
      );
    },
  );

  // M-1 — `keepAlive` is a promise to let go. Both providers hold one while a
  // claim is out; if either is not released the page's state (and the bank
  // account in it) outlives the screen.
  for (final ok in [true, false]) {
    for (final through in ['claim()', 'submit()']) {
      testWidgets('🔴 M-1: after $through ${ok ? 'succeeds' : 'fails'} with '
          'the page already left, neither provider stays alive', (
        tester,
      ) async {
        final answer = Completer<OrderPayment>();
        harness.claimAnswer(() => answer.future);
        final mounted = ValueNotifier<bool>(true);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              paymentRepositoryProvider.overrideWithValue(harness.repository),
              paymentStopwatchFactoryProvider.overrideWithValue(
                () => ManualStopwatch(),
              ),
              ordersRepositoryProvider.overrideWithValue(orders),
            ],
            child: ValueListenableBuilder<bool>(
              valueListenable: mounted,
              builder: (context, on, _) => on
                  ? Consumer(
                      builder: (context, ref, _) {
                        ref.watch(orderPaymentViewModelProvider('o1'));
                        final s = ref.watch(
                          orderPaymentClaimViewModelProvider('o1'),
                        );
                        return Text(
                          'claim=${s.runtimeType}',
                          textDirection: TextDirection.ltr,
                        );
                      },
                    )
                  : const SizedBox(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();
        final container = ProviderScope.containerOf(
          tester.element(find.byType(ValueListenableBuilder<bool>)),
        );
        expect(harness.calls, 1);

        final Future<Object?> pressing = through == 'claim()'
            ? container
                  .read(orderPaymentViewModelProvider('o1').notifier)
                  .claim()
            : container
                  .read(orderPaymentClaimViewModelProvider('o1').notifier)
                  .submit();
        mounted.value = false;
        await tester.pump();
        await tester.pump();
        if (ok) {
          answer.complete(claimedFixture());
        } else {
          answer.completeError(const OrderException(code: 'network_error'));
        }
        await pressing;
        await tester.pump();
        await tester.pump();

        mounted.value = true;
        await tester.pump();
        await tester.pump();
        expect(
          harness.calls,
          2,
          reason: 'the page provider was kept alive past the claim',
        );
        expect(
          find.text('claim=PaymentClaimIdle'),
          findsOneWidget,
          reason: 'the button provider was kept alive past the claim',
        );
      });
    }
  }
}
