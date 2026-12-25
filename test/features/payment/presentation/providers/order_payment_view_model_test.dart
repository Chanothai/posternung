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

  group(
    '🔴 H-1: the status decides, the order of sending only breaks ties',
    () {
      late ProviderContainer container;
      late ProviderSubscription<AsyncValue<OrderPaymentSnapshot>> sub;
      late OrderPaymentViewModel vm;

      Future<void> start() async {
        container = harness.container();
        sub = container.listen(orderPaymentViewModelProvider('o1'), (_, _) {});
        await container.read(orderPaymentViewModelProvider('o1').future);
        vm = container.read(orderPaymentViewModelProvider('o1').notifier);
      }

      OrderStatus? shown() => sub.read().value?.payment.status;

      // GET answers in the order the test completes them.
      final List<Completer<OrderPayment>> gets = [];
      Future<OrderPayment> nextGet() {
        final c = Completer<OrderPayment>();
        gets.add(c);
        return c.future;
      }

      setUp(gets.clear);

      void firstThenPending() {
        var n = 0;
        harness.answer(() {
          n++;
          return n == 1 ? Future.value(orderPaymentFixture()) : nextGet();
        });
      }

      test('rule 1: a GET sent AFTER the claim and answered FIRST with "pay '
          'now" does not make the claim\'s 200 vanish', () async {
        firstThenPending();
        final claim = Completer<OrderPayment>();
        harness.claimAnswer(() => claim.future);
        await start();

        final claiming = vm.claim();
        final reload = vm.refresh();
        gets[0].complete(orderPaymentFixture()); // pay now, answered first
        await reload;
        expect(shown(), OrderStatus.awaitingPayment);

        claim.complete(claimedFixture());
        await claiming;

        expect(shown(), OrderStatus.paymentReview);
        expect(sub.read().isLoading, isFalse);
        expect(sub.read().hasError, isFalse);
      });

      test('rule 1: the same when that GET FAILED first — the claim\'s 200 '
          'replaces the failure', () async {
        firstThenPending();
        final claim = Completer<OrderPayment>();
        harness.claimAnswer(() => claim.future);
        await start();

        final claiming = vm.claim();
        final reload = vm.refresh();
        gets[0].completeError(const OrderException(code: 'network_error'));
        await reload;
        expect(sub.read().hasError, isTrue);

        claim.complete(claimedFixture());
        await claiming;

        expect(shown(), OrderStatus.paymentReview);
        expect(sub.read().hasError, isFalse);
        expect(sub.read().isLoading, isFalse);
      });

      test(
        'rule 1: the claim\'s 200 first, then a GET sent after it answers '
        '"pay now" — dropped, and the page is not left loading (rule 3)',
        () async {
          firstThenPending();
          harness.claimAnswerWith(claimedFixture());
          await start();

          await vm.claim();
          expect(shown(), OrderStatus.paymentReview);

          final reload = vm.refresh(); // sent after the claim
          expect(sub.read().isLoading, isTrue);
          gets[0].complete(orderPaymentFixture());
          await reload;

          expect(shown(), OrderStatus.paymentReview);
          expect(sub.read().isLoading, isFalse);
          expect(sub.read().value!.payment.bankTransfer, isNull);
        },
      );

      test('L-9: after the claim a later FAILED reload does not replace the '
          'page, but it is not swallowed either — it stacks on the answer '
          'shown', () async {
        firstThenPending();
        harness.claimAnswerWith(claimedFixture());
        await start();
        await vm.claim();

        final reload = vm.refresh();
        gets[0].completeError(const OrderException(code: 'network_error'));
        await reload;

        expect(shown(), OrderStatus.paymentReview);
        expect(sub.read().hasError, isTrue);
        expect(sub.read().isLoading, isFalse);
      });

      test('L-9: but a "not found" after the claim stays dropped — it says '
          'nothing about the reload', () async {
        firstThenPending();
        harness.claimAnswerWith(claimedFixture());
        await start();
        await vm.claim();

        final reload = vm.refresh();
        gets[0].completeError(const OrderException(code: 'ORDER_NOT_FOUND'));
        await reload;

        expect(shown(), OrderStatus.paymentReview);
        expect(sub.read().hasError, isFalse);
        expect(sub.read().isLoading, isFalse);
      });

      test('rule 1: a GET still in flight when the claim lands is dropped with '
          'its "pay now", and nothing stays loading', () async {
        firstThenPending();
        final claim = Completer<OrderPayment>();
        harness.claimAnswer(() => claim.future);
        await start();

        final claiming = vm.claim();
        final r1 = vm.refresh();
        final r2 = vm.refresh();
        claim.complete(claimedFixture());
        await claiming;
        gets[0].complete(orderPaymentFixture());
        gets[1].complete(orderPaymentFixture());
        await Future.wait([r1, r2]);

        expect(shown(), OrderStatus.paymentReview);
        expect(sub.read().isLoading, isFalse);
      });

      test('rule 2: a claim whose 200 lands AFTER a read already showed '
          '"confirmed" does not pull it back', () async {
        firstThenPending();
        final claim = Completer<OrderPayment>();
        harness.claimAnswer(() => claim.future);
        await start();

        final claiming = vm.claim();
        final reload = vm.refresh();
        gets[0].complete(
          orderPaymentFixture(status: OrderStatus.awaitingShipment),
        );
        await reload;
        claim.complete(claimedFixture());
        await claiming;

        expect(shown(), OrderStatus.awaitingShipment);
        expect(sub.read().isLoading, isFalse);
      });

      test('rule 2: a GET answering "under review" is NOT dropped because an '
          'even newer GET answered "pay now" first', () async {
        firstThenPending();
        await start();

        final older = vm.refresh(); // sent first
        final newer = vm.refresh(); // sent second
        gets[1].complete(orderPaymentFixture()); // pay now, answered first
        await newer;
        gets[0].complete(claimedFixture()); // under review, answered second
        await older;

        expect(shown(), OrderStatus.paymentReview);
        expect(sub.read().isLoading, isFalse);
      });

      test('rule 2: and once it is under review a later "pay now" is dropped '
          'whatever its number', () async {
        firstThenPending();
        await start();
        final older = vm.refresh();
        final newer = vm.refresh();
        gets[0].complete(claimedFixture());
        await older;
        gets[1].complete(orderPaymentFixture());
        await newer;

        expect(shown(), OrderStatus.paymentReview);
        expect(sub.read().isLoading, isFalse);
      });

      // L-8 — a status this build does not know has no rank (`_rank` → null),
      // so it can neither beat nor lose to a known one on status: the order
      // the requests were sent in decides, and it never raises the bar.
      OrderPayment unknownStatus() => orderPaymentFixture(
        status: null,
        bankTransfer: null,
        orderNo: 'PN-UNKNOWN',
      );
      String? shownOrderNo() => sub.read().value?.payment.orderNo;

      test('L-8: an unknown status from the NEWEST request is shown, even '
          'after "under review" (order of sending decides)', () async {
        firstThenPending();
        harness.claimAnswerWith(claimedFixture());
        await start();
        await vm.claim();
        expect(shown(), OrderStatus.paymentReview);

        final reload = vm.refresh();
        gets[0].complete(unknownStatus());
        await reload;

        expect(shownOrderNo(), 'PN-UNKNOWN');
        expect(sub.read().isLoading, isFalse);
      });

      test('L-8: an unknown status from an OLDER request that lands after a '
          'newer answer is dropped', () async {
        firstThenPending();
        await start();
        final older = vm.refresh();
        final newer = vm.refresh();
        gets[1].complete(claimedFixture());
        await newer;
        gets[0].complete(unknownStatus());
        await older;

        expect(shown(), OrderStatus.paymentReview);
        expect(shownOrderNo(), isNot('PN-UNKNOWN'));
        expect(sub.read().isLoading, isFalse);
      });

      test('L-8: an unknown status already shown does not stop a NEWER '
          'known answer from replacing it', () async {
        firstThenPending();
        await start();
        final older = vm.refresh();
        final newer = vm.refresh();
        gets[0].complete(unknownStatus());
        await older;
        expect(shownOrderNo(), 'PN-UNKNOWN');
        gets[1].complete(claimedFixture());
        await newer;

        expect(shown(), OrderStatus.paymentReview);
      });

      // F-3 — what stays on a claimed page when a later reload goes wrong
      // (the L-9 rule: `_isFailedReloadAfterClaim`).
      test(
        'F-3: after the claim, a reload answering 503 (no account) is '
        'dropped: the page stays "under review", no error, not loading',
        () async {
          firstThenPending();
          harness.claimAnswerWith(claimedFixture());
          await start();
          await vm.claim();
          final reload = vm.refresh();
          gets[0].completeError(
            const OrderException(code: 'PAYMENT_DESTINATION_NOT_CONFIGURED'),
          );
          await reload;

          expect(shown(), OrderStatus.paymentReview);
          expect(sub.read().hasError, isFalse);
          expect(sub.read().isLoading, isFalse);
        },
      );

      test('F-3: after the claim, a reload answering 404 is dropped too — '
          'the page does not turn into "not found"', () async {
        firstThenPending();
        harness.claimAnswerWith(claimedFixture());
        await start();
        await vm.claim();
        final reload = vm.refresh();
        gets[0].completeError(const OrderException(code: 'ORDER_NOT_FOUND'));
        await reload;

        expect(shown(), OrderStatus.paymentReview);
        expect(sub.read().hasError, isFalse);
        expect(sub.read().isLoading, isFalse);
      });

      test('F-3: a reload SENT BEFORE the claim that fails AFTER the claim '
          'was answered is dropped — it is older than the page', () async {
        firstThenPending();
        final claim = Completer<OrderPayment>();
        harness.claimAnswer(() => claim.future);
        await start();
        final reload = vm.refresh();
        final claiming = vm.claim();
        claim.complete(claimedFixture());
        await claiming;
        gets[0].completeError(const OrderException(code: 'network_error'));
        await reload;

        expect(shown(), OrderStatus.paymentReview);
        expect(sub.read().hasError, isFalse);
        expect(sub.read().isLoading, isFalse);
      });

      test('F-3 (the other side): a reload sent AFTER the claim that fails on '
          'the network stays visible as an error stacked on the page, and a '
          'good reload clears it', () async {
        firstThenPending();
        harness.claimAnswerWith(claimedFixture());
        await start();
        await vm.claim();
        final failed = vm.refresh();
        gets[0].completeError(const OrderException(code: 'network_error'));
        await failed;
        expect(shown(), OrderStatus.paymentReview);
        expect(sub.read().hasError, isTrue);
        expect(sub.read().isLoading, isFalse);

        final good = vm.refresh();
        gets[1].complete(claimedFixture());
        await good;
        expect(sub.read().hasError, isFalse);
        expect(shown(), OrderStatus.paymentReview);
      });

      test('rule 3: a dropped answer of the LAST request in flight ends the '
          'loading; one that is not the last leaves it to the last', () async {
        firstThenPending();
        await start();
        final older = vm.refresh();
        final newer = vm.refresh();
        gets[1].complete(claimedFixture()); // newer, shown
        await newer;
        gets[0].complete(orderPaymentFixture()); // dropped
        await older;
        expect(sub.read().isLoading, isFalse);
        expect(shown(), OrderStatus.paymentReview);

        // One request dropped while another is still out: still loading, then
        // the other settles it.
        final a = vm.refresh();
        final b = vm.refresh();
        gets[3].complete(orderPaymentFixture()); // b answers pay now: dropped
        await b;
        expect(sub.read().isLoading, isTrue, reason: 'a is still on its way');
        gets[2].complete(claimedFixture());
        await a;
        expect(sub.read().isLoading, isFalse);
      });

      test('L-1: a claim 404 that lands after a newer read already answered is '
          'dropped; with nothing newer it is the page; after a 200 it never '
          'is', () async {
        firstThenPending();
        final claim = Completer<OrderPayment>();
        harness.claimAnswer(() => claim.future);
        await start();

        final claiming = vm.claim();
        final reload = vm.refresh();
        gets[0].complete(orderPaymentFixture());
        await reload;
        claim.completeError(const OrderException(code: 'ORDER_NOT_FOUND'));
        expect(await claiming, PaymentClaimOutcome.notFound);
        expect(sub.read().hasError, isFalse, reason: 'a newer answer exists');
        expect(shown(), OrderStatus.awaitingPayment);

        // Nothing newer: the 404 is the page.
        harness.claimFails('ORDER_NOT_FOUND');
        await vm.claim();
        expect(sub.read().hasError, isTrue);
      });

      test('L-1: a 404 from a second claim after the first got its 200 is '
          'dropped', () async {
        firstThenPending();
        harness.claimAnswerWith(claimedFixture());
        await start();
        await vm.claim();
        harness.claimFails('ORDER_NOT_FOUND');
        await vm.claim();
        expect(sub.read().hasError, isFalse);
        expect(shown(), OrderStatus.paymentReview);
      });
    },
  );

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
