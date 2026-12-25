// SCR-08 AC-3/AC-5 + ADR-0035 A12-D6 — the clock is the server's span on a
// stopwatch; at zero (or after a failed reload) the page is "checking": it
// hides the account, asks again on a 5 -> 30 s back-off, and never decides
// "overdue" itself.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posternung/features/payment/domain/entities/order_payment.dart';
import 'package:posternung/features/payment/presentation/providers/order_payment_view_model.dart';
import 'package:posternung/features/payment/presentation/providers/payment_countdown_provider.dart';

import '../../../../support/payment_fixtures.dart';
import '../../../../support/payment_harness.dart';

/// Watches both providers the way the screen does and prints the clock:
/// whole seconds (`-` for none), and `!` when the page is checking.
class _Probe extends StatelessWidget {
  const _Probe({this.on});
  final ValueNotifier<bool>? on;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: on ?? ValueNotifier<bool>(true),
    builder: (context, shown, _) => !shown
        ? const SizedBox()
        : Consumer(
            builder: (context, ref, _) {
              ref.watch(orderPaymentViewModelProvider('o1'));
              final c = ref.watch(paymentCountdownProvider('o1'));
              final d = c.remaining;
              return Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  '${d == null ? '-' : d.inSeconds}${c.checking ? '!' : ''}',
                ),
              );
            },
          ),
  );
}

void main() {
  late PaymentHarness harness;
  setUp(() => harness = PaymentHarness());

  Future<void> pumpProbe(WidgetTester tester, {ValueNotifier<bool>? on}) async {
    await tester.pumpWidget(harness.scope(_Probe(on: on)));
    await tester.pump();
    await tester.pump();
  }

  String shown(WidgetTester tester) =>
      tester.widget<Text>(find.byType(Text)).data!;

  /// Lets answers land without moving the fake clock.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
  }

  OrderPayment twoSecondsLeft() => orderPaymentFixture(
    serverReceivedAt: DateTime.utc(2026, 12, 25, 12, 59, 58),
  );

  /// The server's clock already at (past) the due time, flag still false.
  OrderPayment atZero() => orderPaymentFixture(
    serverReceivedAt: DateTime.utc(2026, 12, 25, 13, 0, 1),
  );
  OrderPayment fiveMinutesLeft() =>
      orderPaymentFixture(serverReceivedAt: DateTime.utc(2026, 12, 25, 12, 55));

  /// The first answer has 2 s left; the clock is then pushed past zero.
  Future<void> reachZero(WidgetTester tester) async {
    harness.clock.manualElapsed = const Duration(seconds: 3);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
  }

  testWidgets('counts down from the SERVER span (due minus the Date header), '
      'whatever day the device thinks it is', (tester) async {
    harness.answerWith(
      orderPaymentFixture(
        // A date nowhere near today: only the server's two clocks matter.
        serverReceivedAt: DateTime.utc(2099, 3, 1, 8),
        paymentDueAt: DateTime.utc(2099, 3, 1, 8, 10),
      ),
    );
    await pumpProbe(tester);
    expect(shown(tester), '600');

    harness.clock.manualElapsed = const Duration(minutes: 4);
    await tester.pump(const Duration(seconds: 1));
    expect(shown(tester), '360');
  });

  testWidgets('🔴 mutation "device clock": real elapsed time that did not '
      'pass through the stopwatch moves nothing', (tester) async {
    harness.answerWith(orderPaymentFixture());
    await pumpProbe(tester);
    await tester.pump(const Duration(minutes: 5)); // the fake wall clock moves
    expect(
      shown(tester),
      '1800',
      reason: 'the stopwatch did not move, so neither may the clock',
    );
  });

  testWidgets('only a payable order has a clock: overdue and no-account show '
      'none, and are never "checking"', (tester) async {
    for (final payment in [
      orderPaymentFixture(isPaymentOverdue: true, bankTransfer: null),
      orderPaymentFixture(bankTransfer: null),
    ]) {
      harness.answerWith(payment);
      await pumpProbe(tester);
      expect(shown(tester), '-');
      await tester.pumpWidget(const SizedBox());
    }
  });

  group('no usable clock -> asks every 60 s while payable (A12-D6)', () {
    testWidgets('no Date header: no number, and a new ask each minute', (
      tester,
    ) async {
      harness.answerWith(orderPaymentFixture(noServerNow: true));
      await pumpProbe(tester);
      expect(shown(tester), '-');
      expect(harness.calls, 1);

      await tester.pump(const Duration(seconds: 59));
      expect(harness.calls, 1, reason: 'not before the minute is up');
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);
      expect(harness.calls, 2);

      await tester.pump(const Duration(seconds: 60));
      await settle(tester);
      expect(harness.calls, 3);
      expect(shown(tester), '-', reason: 'still no clock, still not checking');
    });

    testWidgets('payment_due_at null: same', (tester) async {
      harness.answerWith(orderPaymentFixture(noDueAt: true));
      await pumpProbe(tester);
      expect(shown(tester), '-');
      await tester.pump(const Duration(seconds: 60));
      await settle(tester);
      expect(harness.calls, 2);
    });

    testWidgets('the minute poll stops when the order is no longer payable', (
      tester,
    ) async {
      var n = 0;
      harness.answer(() async {
        n++;
        return n == 1
            ? orderPaymentFixture(noServerNow: true)
            : orderPaymentFixture(isPaymentOverdue: true, bankTransfer: null);
      });
      await pumpProbe(tester);
      await tester.pump(const Duration(seconds: 60));
      await settle(tester);
      expect(harness.calls, 2);
      await tester.pump(const Duration(minutes: 5));
      expect(harness.calls, 2, reason: 'overdue: nothing left to ask');
    });
  });

  group('🔴 zero -> checking', () {
    testWidgets('reaching zero hides the account at once, asks the server, and '
        'a good answer with time left puts the page back', (tester) async {
      final second = Completer<OrderPayment>();
      var n = 0;
      harness.answer(
        () => ++n == 1 ? Future.value(twoSecondsLeft()) : second.future,
      );
      await pumpProbe(tester);
      expect(shown(tester), '2');
      expect(harness.calls, 1);

      harness.clock.manualElapsed = const Duration(seconds: 3);
      await tester.pump(const Duration(seconds: 1));
      // The answer is not in yet: the account is already hidden.
      expect(shown(tester), '0!');
      expect(harness.calls, 2, reason: 'zero must ask the server again');

      second.complete(fiveMinutesLeft());
      await settle(tester);
      expect(shown(tester), '300', reason: 'span > 0 again: back to payable');
      expect(harness.clocks, hasLength(2));

      // The new stopwatch drives the display now.
      harness.clock.manualElapsed = const Duration(minutes: 1);
      await tester.pump(const Duration(seconds: 1));
      expect(shown(tester), '240');
    });

    testWidgets('the server still says "not overdue" at zero: stays checking '
        'and asks again after 5, 10, 20, 30, 30 s', (tester) async {
      harness.answerSequence([twoSecondsLeft(), atZero()]);
      await pumpProbe(tester);
      await reachZero(tester);
      expect(harness.calls, 2);
      expect(shown(tester), '0!');

      var expected = 2;
      for (final wait in [5, 10, 20, 30, 30]) {
        await tester.pump(Duration(seconds: wait - 1));
        expect(harness.calls, expected, reason: 'not before ${wait}s');
        await tester.pump(const Duration(seconds: 1));
        await settle(tester);
        expected++;
        expect(harness.calls, expected, reason: 'at ${wait}s');
        expect(shown(tester), '0!');
      }
    });

    testWidgets('the reload at zero fails: checking, and the poll goes on '
        'until an answer arrives; then it stops', (tester) async {
      var n = 0;
      harness.answer(() async {
        n++;
        if (n == 1) return twoSecondsLeft();
        if (n <= 3) throw Exception('offline');
        return fiveMinutesLeft();
      });
      await pumpProbe(tester);
      await reachZero(tester);
      expect(harness.calls, 2);
      expect(shown(tester), '0!');

      await tester.pump(const Duration(seconds: 5));
      await settle(tester);
      expect(harness.calls, 3);
      expect(shown(tester), '0!');

      await tester.pump(const Duration(seconds: 10));
      await settle(tester);
      expect(harness.calls, 4);
      expect(shown(tester), '300', reason: 'answered with time left');

      await tester.pump(const Duration(minutes: 2));
      expect(harness.calls, 4, reason: 'healthy again: nobody is asking');
    });

    testWidgets('the server finally says overdue: the page is no longer '
        'checking and stops asking (overdue is the server\'s word)', (
      tester,
    ) async {
      var n = 0;
      harness.answer(() async {
        n++;
        return n == 1
            ? twoSecondsLeft()
            : orderPaymentFixture(isPaymentOverdue: true, bankTransfer: null);
      });
      await pumpProbe(tester);
      await reachZero(tester);
      expect(shown(tester), '-');
      await tester.pump(const Duration(minutes: 2));
      expect(harness.calls, 2);
    });

    testWidgets('an answer that is ALREADY at zero (clock skew) is checking '
        'from the start and asks after 5 s — not at once, not never', (
      tester,
    ) async {
      harness.answerWith(
        orderPaymentFixture(
          serverReceivedAt: DateTime.utc(2026, 12, 25, 13, 0, 1),
        ),
      );
      await pumpProbe(tester);
      expect(shown(tester), '0!');
      expect(harness.calls, 1);
      await tester.pump(const Duration(seconds: 4));
      expect(harness.calls, 1);
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);
      expect(harness.calls, 2);
    });
  });

  group('🔴 a failed reload while payable -> checking', () {
    testWidgets('the old account is not left standing', (tester) async {
      var n = 0;
      harness.answer(() async {
        if (++n == 1) return orderPaymentFixture();
        throw Exception('offline');
      });
      await pumpProbe(tester);
      expect(shown(tester), '1800');

      await ProviderScope.containerOf(
        tester.element(find.byType(Text)),
      ).read(orderPaymentViewModelProvider('o1').notifier).refresh();
      await settle(tester);

      expect(shown(tester), '1800!');
      // …and it keeps asking on the back-off.
      await tester.pump(const Duration(seconds: 5));
      await settle(tester);
      expect(harness.calls, 3);
    });
  });

  group('only while the screen is open and the app is in front', () {
    testWidgets('leaving the screen stops everything, checking or not', (
      tester,
    ) async {
      harness.answerSequence([twoSecondsLeft(), atZero()]);
      final on = ValueNotifier<bool>(true);
      await pumpProbe(tester, on: on);
      await reachZero(tester);
      expect(shown(tester), '0!');
      final asked = harness.calls;

      on.value = false;
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(minutes: 5));
      expect(harness.calls, asked);
      // `testWidgets` also fails the test if a Timer is left pending.
    });

    testWidgets('the app in the background: no asking; back in front: asking '
        'again', (tester) async {
      var n = 0;
      harness.answer(() async {
        if (++n == 1) return twoSecondsLeft();
        throw Exception('offline');
      });
      await pumpProbe(tester);
      await reachZero(tester);
      expect(harness.calls, 2);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      await tester.pump(const Duration(minutes: 5));
      expect(harness.calls, 2, reason: 'nobody is looking: do not ask');

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      await settle(tester);
      expect(harness.calls, 3);
    });

    testWidgets('a payable page in the background does not tick or poll', (
      tester,
    ) async {
      harness.answerWith(orderPaymentFixture(noServerNow: true));
      await pumpProbe(tester);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      await tester.pump(const Duration(minutes: 5));
      expect(harness.calls, 1);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
    });
  });

  group(
    '🔴 critic round 2 (N-5/N-6): one ask at a time, only while in front',
    () {
      testWidgets(
        'N-5 no second ask is stacked while one is still on its way — '
        'however long it takes',
        (tester) async {
          final stuck = Completer<OrderPayment>();
          var n = 0;
          harness.answer(
            () => ++n == 1 ? Future.value(twoSecondsLeft()) : stuck.future,
          );
          await pumpProbe(tester);
          await reachZero(tester);
          expect(harness.calls, 2);

          await tester.pump(const Duration(minutes: 10));
          expect(harness.calls, 2, reason: 'the ask is still out: ask nothing');
          expect(shown(tester), '0!');

          stuck.complete(fiveMinutesLeft());
          await settle(tester);
          expect(shown(tester), '300');
        },
      );

      testWidgets('N-5 an ask that ends while the app is NOT in front does not '
          'arm another one (the deleted fallback timer would have)', (
        tester,
      ) async {
        final inFlight = Completer<OrderPayment>();
        var n = 0;
        harness.answer(
          () => ++n == 1 ? Future.value(twoSecondsLeft()) : inFlight.future,
        );
        await pumpProbe(tester);
        await reachZero(tester);
        expect(harness.calls, 2);

        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        inFlight.completeError(Exception('offline'));
        await settle(tester);
        await tester.pump(const Duration(minutes: 5));
        expect(harness.calls, 2, reason: 'backgrounded: no asking at all');

        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
      });

      testWidgets('N-6 "inactive" (the app switcher, a call banner) is not in '
          'front either: no asking until it is resumed', (tester) async {
        var n = 0;
        harness.answer(() async {
          if (++n == 1) return twoSecondsLeft();
          throw Exception('offline');
        });
        await pumpProbe(tester);
        await reachZero(tester);
        expect(harness.calls, 2);

        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        await tester.pump();
        await tester.pump(const Duration(minutes: 5));
        expect(harness.calls, 2);

        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 5));
        await settle(tester);
        expect(harness.calls, 3);
      });

      testWidgets('N-6 a healthy answer resets the back-off: the next time the '
          'page is checking it asks after 5 s again, not 20', (tester) async {
        var n = 0;
        harness.answer(() async {
          n++;
          if (n == 1) return twoSecondsLeft();
          if (n <= 3) throw Exception('offline'); // asks 2 and 3 fail
          return fiveMinutesLeft(); // ask 4 (after 5 s + 10 s) is healthy
        });
        await pumpProbe(tester);
        await reachZero(tester);
        await tester.pump(const Duration(seconds: 5));
        await settle(tester);
        await tester.pump(const Duration(seconds: 10));
        await settle(tester);
        expect(harness.calls, 4);
        expect(shown(tester), '300');

        // Checking again: the new stopwatch runs out and the reload fails.
        // From here on every ask fails.
        harness.answer(() async => throw Exception('offline'));
        harness.clock.manualElapsed = const Duration(minutes: 6);
        await tester.pump(const Duration(seconds: 1));
        await settle(tester);
        expect(harness.calls, 5);
        expect(shown(tester), '0!');

        await tester.pump(const Duration(seconds: 4));
        expect(harness.calls, 5, reason: 'not before 5 s');
        await tester.pump(const Duration(seconds: 1));
        await settle(tester);
        expect(harness.calls, 6, reason: 'back-off restarted at 5 s');
      });
    },
  );
}
