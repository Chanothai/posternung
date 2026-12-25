import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posternung/core/catalog/order_payment_status.dart';
import 'package:posternung/core/catalog/order_status.dart';
import 'package:posternung/core/error/order_exception.dart';
import 'package:posternung/features/payment/domain/entities/order_payment.dart';
import 'package:posternung/features/payment/presentation/providers/order_payment_view_model.dart';
import 'package:posternung/features/payment/presentation/state/order_payment_snapshot.dart';

import '../../../../support/payment_fixtures.dart';
import '../../../../support/payment_harness.dart';

void main() {
  _disposalTests();
  late PaymentHarness harness;
  setUp(() => harness = PaymentHarness());

  test('loads the order it was keyed on and anchors a stopwatch on the '
      'answer', () async {
    harness.answerWith(orderPaymentFixture());
    final container = harness.container();

    final snapshot = await container.read(
      orderPaymentViewModelProvider('o1').future,
    );

    expect(snapshot.payment.bankTransfer!.accountNo, '1111111111');
    expect(harness.clocks, hasLength(1));
    expect(snapshot.stopwatch, same(harness.clock));
  });

  test('an OrderException arrives as an AsyncError carrying it (404/503 are '
      'answers the screen draws, not crashes)', () async {
    harness.answer(
      () async => throw const OrderException(code: 'ORDER_NOT_FOUND'),
    );
    final container = harness.container();
    final sub = container.listen(
      orderPaymentViewModelProvider('o1'),
      (_, _) {},
    );
    await Future<void>.delayed(Duration.zero);
    final state = sub.read();
    expect(state.hasError, isTrue);
    expect((state.error as OrderException).code, 'ORDER_NOT_FOUND');
  });

  test('a failed build is NOT retried by Riverpod on its own (a 404 would '
      'otherwise be asked ten times)', () async {
    harness.answer(
      () async => throw const OrderException(code: 'ORDER_NOT_FOUND'),
    );
    final container = harness.container();
    container.listen(orderPaymentViewModelProvider('o1'), (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(harness.calls, 1);
  });

  test('refresh() re-asks, keeps the old answer while it runs, and re-anchors '
      'on a NEW stopwatch', () async {
    final second = Completer<OrderPayment>();
    var n = 0;
    harness.answer(() {
      n++;
      return n == 1 ? Future.value(orderPaymentFixture()) : second.future;
    });
    final container = harness.container();
    final sub = container.listen(
      orderPaymentViewModelProvider('o1'),
      (_, _) {},
    );
    await container.read(orderPaymentViewModelProvider('o1').future);
    final firstClock = harness.clock;

    final refreshing = container
        .read(orderPaymentViewModelProvider('o1').notifier)
        .refresh();
    // Still the old answer (not a spinner) — and flagged as loading, so the
    // screen can say it is updating.
    expect(sub.read().hasValue, isTrue);
    expect(sub.read().isLoading, isTrue);

    second.complete(orderPaymentFixture(bankTransfer: bankSetB));
    await refreshing;

    expect(
      sub.read().value!.payment.bankTransfer!.accountNo,
      bankSetB.accountNo,
    );
    expect(harness.clocks, hasLength(2));
    expect(sub.read().value!.stopwatch, same(harness.clock));
    expect(harness.clock, isNot(same(firstClock)));
  });

  test(
    'a refresh that fails stacks the error on the previous answer',
    () async {
      var n = 0;
      harness.answer(() async {
        if (++n == 1) return orderPaymentFixture();
        throw const OrderException(code: 'network_error');
      });
      final container = harness.container();
      final sub = container.listen(
        orderPaymentViewModelProvider('o1'),
        (_, _) {},
      );
      await container.read(orderPaymentViewModelProvider('o1').future);
      await container
          .read(orderPaymentViewModelProvider('o1').notifier)
          .refresh();

      expect(sub.read().hasValue, isTrue);
      expect(sub.read().hasError, isTrue);
    },
  );

  test('retry() shows the spinner again, then the answer', () async {
    var n = 0;
    harness.answer(() async {
      if (++n == 1) throw const OrderException(code: 'network_error');
      return orderPaymentFixture();
    });
    final container = harness.container();
    final sub = container.listen(
      orderPaymentViewModelProvider('o1'),
      (_, _) {},
    );
    await Future<void>.delayed(Duration.zero);
    expect(sub.read().hasError, isTrue);

    final retrying = container
        .read(orderPaymentViewModelProvider('o1').notifier)
        .retry();
    expect(sub.read().isLoading, isTrue);
    await retrying;
    expect(sub.read().hasValue, isTrue);
  });

  group('🔴 answers that arrive out of order (A12-D6)', () {
    // The n-th call to the API is answered by completers[n].
    late List<Completer<OrderPayment>> asks;
    late ProviderContainer container;
    late ProviderSubscription<AsyncValue<OrderPaymentSnapshot>> sub;

    Future<void> start() async {
      asks = [];
      var n = 0;
      harness.answer(() {
        if (n++ == 0) return Future.value(orderPaymentFixture());
        final c = Completer<OrderPayment>();
        asks.add(c);
        return c.future;
      });
      container = harness.container();
      sub = container.listen(orderPaymentViewModelProvider('o1'), (_, _) {});
      await container.read(orderPaymentViewModelProvider('o1').future);
    }

    String account() => sub.read().value!.payment.bankTransfer!.accountNo;

    test('an OLD answer that lands after a NEWER one is dropped', () async {
      await start();
      final vm = container.read(orderPaymentViewModelProvider('o1').notifier);
      final a = vm.refresh(); // sent first
      final b = vm.refresh(); // sent second
      asks[1].complete(orderPaymentFixture(bankTransfer: bankSetB));
      await b;
      expect(account(), bankSetB.accountNo);

      asks[0].complete(orderPaymentFixture(bankTransfer: bankSetA));
      await a;
      expect(
        account(),
        bankSetB.accountNo,
        reason: 'the slow, older answer must not paint over the newer one',
      );
    });

    test(
      'an OLD failure that lands after a NEWER success is dropped too',
      () async {
        await start();
        final vm = container.read(orderPaymentViewModelProvider('o1').notifier);
        final a = vm.refresh();
        final b = vm.refresh();
        asks[1].complete(orderPaymentFixture(bankTransfer: bankSetB));
        await b;
        asks[0].completeError(Exception('late failure'));
        await a;
        expect(sub.read().hasError, isFalse);
        expect(account(), bankSetB.accountNo);
      },
    );

    test('in order, both land: the later one wins', () async {
      await start();
      final vm = container.read(orderPaymentViewModelProvider('o1').notifier);
      final a = vm.refresh();
      final b = vm.refresh();
      asks[0].complete(orderPaymentFixture(bankTransfer: bankSetA));
      await a;
      asks[1].complete(orderPaymentFixture(bankTransfer: bankSetB));
      await b;
      expect(account(), bankSetB.accountNo);
    });
  });

  group('🔴 N-1: the answer of build() is a request like any other', () {
    test('a reload that answered while the first load was still on its way '
        'is not overwritten by the first load\'s older answer', () async {
      final first = Completer<OrderPayment>();
      var n = 0;
      harness.answer(() {
        n++;
        return n == 1
            ? first.future
            : Future.value(orderPaymentFixture(bankTransfer: bankSetB));
      });
      final container = harness.container();
      final sub = container.listen(
        orderPaymentViewModelProvider('o1'),
        (_, _) {},
      );
      await container
          .read(orderPaymentViewModelProvider('o1').notifier)
          .refresh();
      expect(sub.read().value!.payment.bankTransfer!.accountNo, '2222222222');

      first.complete(orderPaymentFixture(bankTransfer: bankSetA));
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(
        sub.read().value!.payment.bankTransfer!.accountNo,
        '2222222222',
        reason: 'the older first load must not paint over the newer reload',
      );
    });

    test('same for a claim answer: the first load that lands after it is '
        'dropped, so the page does not go back to "pay now"', () async {
      final first = Completer<OrderPayment>();
      harness.answer(() => first.future);
      harness.claimAnswerWith(claimedFixture());
      final container = harness.container();
      final sub = container.listen(
        orderPaymentViewModelProvider('o1'),
        (_, _) {},
      );
      await container
          .read(orderPaymentViewModelProvider('o1').notifier)
          .claim();
      expect(sub.read().value!.payment.status, OrderStatus.paymentReview);

      first.complete(orderPaymentFixture());
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(sub.read().value!.payment.status, OrderStatus.paymentReview);
    });

    test('an older failed first load does not replace a newer good answer '
        'with an error either', () async {
      final first = Completer<OrderPayment>();
      var n = 0;
      harness.answer(() {
        n++;
        return n == 1 ? first.future : Future.value(orderPaymentFixture());
      });
      final container = harness.container();
      final sub = container.listen(
        orderPaymentViewModelProvider('o1'),
        (_, _) {},
      );
      await container
          .read(orderPaymentViewModelProvider('o1').notifier)
          .refresh();
      first.completeError(const OrderException(code: 'network_error'));
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(sub.read().hasError, isFalse);
      expect(sub.read().value!.payment.status, OrderStatus.awaitingPayment);
    });
  });

  group('🔴 N-4/N-7: retry() takes a number and is not stacked', () {
    test(
      'a retry whose answer lands after a newer reload\'s is dropped',
      () async {
        final asks = <Completer<OrderPayment>>[];
        var n = 0;
        harness.answer(() {
          if (n++ == 0) {
            return Future.error(const OrderException(code: 'network_error'));
          }
          final c = Completer<OrderPayment>();
          asks.add(c);
          return c.future;
        });
        final container = harness.container();
        final sub = container.listen(
          orderPaymentViewModelProvider('o1'),
          (_, _) {},
        );
        await Future<void>.delayed(Duration.zero);
        expect(sub.read().hasError, isTrue);
        final vm = container.read(orderPaymentViewModelProvider('o1').notifier);

        final retrying = vm.retry(); // sent first
        final refreshing = vm.refresh(); // sent second
        asks[1].complete(orderPaymentFixture(bankTransfer: bankSetB));
        await refreshing;
        asks[0].complete(orderPaymentFixture(bankTransfer: bankSetA));
        await retrying;

        expect(sub.read().value!.payment.bankTransfer!.accountNo, '2222222222');
      },
    );

    test(
      'a second retry() while one is on its way asks nothing more',
      () async {
        var n = 0;
        final slow = Completer<OrderPayment>();
        harness.answer(() {
          if (n++ == 0) {
            return Future.error(const OrderException(code: 'network_error'));
          }
          return slow.future;
        });
        final container = harness.container();
        container.listen(orderPaymentViewModelProvider('o1'), (_, _) {});
        await Future<void>.delayed(Duration.zero);
        final vm = container.read(orderPaymentViewModelProvider('o1').notifier);

        final a = vm.retry();
        final b = vm.retry();
        final c = vm.retry();
        expect(harness.calls, 2, reason: 'the first load + ONE retry');
        slow.complete(orderPaymentFixture());
        await Future.wait([a, b, c]);
        expect(harness.calls, 2);
      },
    );
  });

  group('claim()', () {
    late ProviderContainer container;
    late ProviderSubscription<AsyncValue<OrderPaymentSnapshot>> sub;
    late OrderPaymentViewModel vm;

    Future<void> start() async {
      container = harness.container();
      sub = container.listen(orderPaymentViewModelProvider('o1'), (_, _) {});
      await container.read(orderPaymentViewModelProvider('o1').future);
      vm = container.read(orderPaymentViewModelProvider('o1').notifier);
    }

    test('200: the claim\'s own answer is the page — no second GET — and it '
        'carries a NEW stopwatch', () async {
      harness.answerWith(orderPaymentFixture());
      harness.claimAnswerWith(claimedFixture());
      await start();
      final before = harness.clocks.length;

      expect(await vm.claim(), PaymentClaimOutcome.applied);

      final payment = sub.read().value!.payment;
      expect(payment.status, OrderStatus.paymentReview);
      expect(payment.paymentStatus, OrderPaymentStatus.claimed);
      expect(payment.bankTransfer, isNull);
      expect(harness.calls, 1, reason: 'no GET after the claim');
      expect(harness.claimCalls, 1);
      expect(harness.clocks.length, before + 1);
      expect(sub.read().value!.stopwatch, same(harness.clock));
    });

    test('🔴 a GET sent BEFORE the claim whose answer lands AFTER it cannot '
        'pull the page back to "pay now"', () async {
      final asks = <Completer<OrderPayment>>[];
      var n = 0;
      harness.answer(() {
        if (n++ == 0) return Future.value(orderPaymentFixture());
        final c = Completer<OrderPayment>();
        asks.add(c);
        return c.future;
      });
      harness.claimAnswerWith(claimedFixture());
      await start();

      final reloading = vm.refresh(); // the GET: sent first, slow
      await vm.claim(); // the claim: sent second, answers first
      expect(sub.read().value!.payment.status, OrderStatus.paymentReview);

      asks[0].complete(orderPaymentFixture()); // the stale "pay now"
      await reloading;

      final payment = sub.read().value!.payment;
      expect(payment.status, OrderStatus.paymentReview);
      expect(payment.bankTransfer, isNull);
    });

    test('a GET sent while the claim is on its way and answered after it is '
        'dropped as well (it may predate the claim on the server)', () async {
      final claim = Completer<OrderPayment>();
      final asks = <Completer<OrderPayment>>[];
      var n = 0;
      harness.answer(() {
        if (n++ == 0) return Future.value(orderPaymentFixture());
        final c = Completer<OrderPayment>();
        asks.add(c);
        return c.future;
      });
      harness.claimAnswer(() => claim.future);
      await start();

      final claiming = vm.claim();
      final reloading = vm.refresh(); // sent after the claim, before its answer
      claim.complete(claimedFixture());
      await claiming;
      asks[0].complete(orderPaymentFixture());
      await reloading;

      expect(sub.read().value!.payment.status, OrderStatus.paymentReview);
    });

    test('a GET sent AFTER the claim\'s answer is a real newer answer and '
        'wins', () async {
      harness.answerWith(orderPaymentFixture());
      harness.claimAnswerWith(claimedFixture());
      await start();
      await vm.claim();

      harness.answerWith(
        orderPaymentFixture(
          status: OrderStatus.awaitingShipment,
          paymentStatus: OrderPaymentStatus.verified,
          bankTransfer: null,
        ),
      );
      await vm.refresh();
      expect(sub.read().value!.payment.status, OrderStatus.awaitingShipment);
    });

    test('a claim answer that lands after a NEWER read already showed '
        'something is dropped — the newer read is the truth', () async {
      final claim = Completer<OrderPayment>();
      var reads = 0;
      harness.answer(() async {
        reads++;
        return reads == 1
            ? orderPaymentFixture()
            : orderPaymentFixture(
                status: OrderStatus.awaitingShipment,
                paymentStatus: OrderPaymentStatus.verified,
                bankTransfer: null,
              );
      });
      harness.claimAnswer(() => claim.future);
      await start();

      final claiming = vm.claim(); // sent first, slow
      await vm.refresh(); // sent second, answered first: the shop verified
      expect(sub.read().value!.payment.status, OrderStatus.awaitingShipment);

      claim.complete(claimedFixture()); // "under review" — already history
      expect(await claiming, PaymentClaimOutcome.applied);

      expect(sub.read().value!.payment.status, OrderStatus.awaitingShipment);
    });

    test('🔴 409: asks again and shows what the order REALLY is', () async {
      var reads = 0;
      harness.answer(() async {
        reads++;
        return reads == 1
            ? orderPaymentFixture()
            : orderPaymentFixture(
                status: OrderStatus.cancelled,
                bankTransfer: null,
              );
      });
      harness.claimFails('ORDER_TRANSITION_NOT_ALLOWED');
      await start();

      expect(await vm.claim(), PaymentClaimOutcome.reloaded);

      expect(harness.calls, 2, reason: 'the reload');
      expect(sub.read().value!.payment.status, OrderStatus.cancelled);
    });

    test('404: the page goes to "not found" and keeps no account in view '
        'logic (the error wins)', () async {
      harness.answerWith(orderPaymentFixture());
      harness.claimFails('ORDER_NOT_FOUND');
      await start();

      expect(await vm.claim(), PaymentClaimOutcome.notFound);

      expect(sub.read().hasError, isTrue);
      expect((sub.read().error as OrderException).code, 'ORDER_NOT_FOUND');
      expect(harness.calls, 1, reason: 'no reload for a 404');
    });

    test('429: reported, the page is untouched, nothing is reloaded', () async {
      harness.answerWith(orderPaymentFixture());
      harness.claimFails('PAYMENT_CLAIM_RATE_LIMITED');
      await start();
      final before = sub.read().value;

      expect(await vm.claim(), PaymentClaimOutcome.rateLimited);

      expect(sub.read().value, same(before));
      expect(sub.read().hasError, isFalse);
      expect(harness.calls, 1);
    });

    test('network failure and 5xx: "failed", the page is untouched', () async {
      harness.answerWith(orderPaymentFixture());
      await start();
      final before = sub.read().value;
      for (final code in ['network_error', 'server_error', 'unknown_error']) {
        harness.claimFails(code);
        expect(await vm.claim(), PaymentClaimOutcome.failed, reason: code);
      }
      expect(sub.read().value, same(before));
      expect(sub.read().hasError, isFalse);
    });

    test(
      'an exception that is not an OrderException is "failed" too',
      () async {
        harness.answerWith(orderPaymentFixture());
        harness.claimAnswer(() async => throw StateError('boom'));
        await start();
        expect(await vm.claim(), PaymentClaimOutcome.failed);
      },
    );

    test('pressing again after a failure sends a second claim (it is safe — '
        'A12-D2) and can succeed', () async {
      harness.answerWith(orderPaymentFixture());
      harness.claimFails('network_error');
      await start();
      expect(await vm.claim(), PaymentClaimOutcome.failed);

      harness.claimAnswerWith(claimedFixture());
      expect(await vm.claim(), PaymentClaimOutcome.applied);
      expect(harness.claimCalls, 2);
      expect(sub.read().value!.payment.status, OrderStatus.paymentReview);
    });
  });
}

void _disposalTests() {
  late PaymentHarness harness;
  setUp(() => harness = PaymentHarness());

  testWidgets('🔴 AC-13 mutation (autoDispose): the account does not outlive '
      'its screen — remounting asks the API again instead of finding the old '
      'answer', (tester) async {
    harness.answerWith(orderPaymentFixture());
    final mounted = ValueNotifier<bool>(true);
    await tester.pumpWidget(harness.scope(_Probe(mounted: mounted)));
    await tester.pump();
    expect(harness.calls, 1);

    mounted.value = false;
    await tester.pump();
    await tester.pump();
    mounted.value = true;
    await tester.pump();
    await tester.pump();
    expect(
      harness.calls,
      2,
      reason: 'kept alive => the second mount reuses it',
    );
  });

  testWidgets('a refresh that lands after the screen left does not throw '
      '(`ref.mounted`)', (tester) async {
    final slow = Completer<OrderPayment>();
    var n = 0;
    harness.answer(() {
      n++;
      return n == 1 ? Future.value(orderPaymentFixture()) : slow.future;
    });
    final mounted = ValueNotifier<bool>(true);
    await tester.pumpWidget(harness.scope(_Probe(mounted: mounted)));
    await tester.pump();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(_Probe)),
    );
    final refreshing = container
        .read(orderPaymentViewModelProvider('o1').notifier)
        .refresh();

    mounted.value = false;
    await tester.pump();
    await tester.pump();
    slow.complete(orderPaymentFixture());

    await expectLater(refreshing, completes);
  });
}

/// Mounts [Consumer] reading the provider, and lets a test unmount it. A
/// widget test rather than a bare container because flutter_riverpod disposes
/// an `autoDispose` provider on the next *frame*, which a plain `test()` never
/// produces.
class _Probe extends StatefulWidget {
  const _Probe({required this.mounted});
  final ValueNotifier<bool> mounted;

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: widget.mounted,
    builder: (context, on, _) => on
        ? Consumer(
            builder: (context, ref, _) {
              ref.watch(orderPaymentViewModelProvider('o1'));
              return const SizedBox();
            },
          )
        : const SizedBox(),
  );
}
