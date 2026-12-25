// SCR-08 AC-3/AC-5 — the clock is the server's span on a stopwatch, and at
// zero it asks; it never decides.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posternung/features/payment/presentation/providers/order_payment_view_model.dart';
import 'package:posternung/features/payment/presentation/providers/payment_countdown_provider.dart';

import '../../../../support/payment_fixtures.dart';
import '../../../../support/payment_harness.dart';

/// Watches both providers the way the screen does and prints the countdown
/// as whole seconds (`-` for null) so a test can read it.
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
              final d = ref.watch(paymentCountdownProvider('o1'));
              return Directionality(
                textDirection: TextDirection.ltr,
                child: Text(d == null ? '-' : '${d.inSeconds}'),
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

  testWidgets('no server clock => no number, and nothing ticking', (
    tester,
  ) async {
    harness.answerWith(orderPaymentFixture(noServerNow: true));
    await pumpProbe(tester);
    expect(shown(tester), '-');
    // `testWidgets` fails the test at the end if a Timer is still pending, so
    // an unconditional Timer.periodic here would be caught.
  });

  testWidgets('only a payable order has a clock: overdue and no-account show '
      'none', (tester) async {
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

  testWidgets('reaching zero reloads ONCE and the new answer re-anchors the '
      'clock (AC-3)', (tester) async {
    harness.answerSequence([
      orderPaymentFixture(
        serverReceivedAt: DateTime.utc(2026, 12, 25, 12, 59, 58),
      ), // 2 s left
      orderPaymentFixture(
        serverReceivedAt: DateTime.utc(2026, 12, 25, 12, 55),
      ), // 5 min left
    ]);
    await pumpProbe(tester);
    expect(shown(tester), '2');
    expect(harness.calls, 1);

    harness.clock.manualElapsed = const Duration(seconds: 3);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    await tester.pump();

    expect(harness.calls, 2, reason: 'zero must ask the server again');
    expect(shown(tester), '300');
    expect(harness.clocks, hasLength(2));

    // The old stopwatch is irrelevant now; the new one drives the display.
    harness.clock.manualElapsed = const Duration(minutes: 1);
    await tester.pump(const Duration(seconds: 1));
    expect(shown(tester), '240');
  });

  testWidgets('🔴 reaching zero does NOT mark the order overdue by itself: '
      'when the reload fails the last answer stays and the clock parks at 0', (
    tester,
  ) async {
    var n = 0;
    harness.answer(() async {
      if (++n == 1) {
        return orderPaymentFixture(
          serverReceivedAt: DateTime.utc(2026, 12, 25, 12, 59, 58),
        );
      }
      throw Exception('offline');
    });
    await pumpProbe(tester);
    harness.clock.manualElapsed = const Duration(seconds: 3);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    await tester.pump();

    expect(shown(tester), '0');
    expect(harness.calls, 2);
    // …and it does not keep hammering.
    await tester.pump(const Duration(seconds: 30));
    expect(harness.calls, 2);
  });

  testWidgets('an answer that is ALREADY at zero (clock skew) does not spin a '
      'reload loop', (tester) async {
    harness.answerWith(
      orderPaymentFixture(
        serverReceivedAt: DateTime.utc(2026, 12, 25, 13, 0, 1),
      ),
    );
    await pumpProbe(tester);
    await tester.pump(const Duration(seconds: 10));
    expect(shown(tester), '0');
    expect(harness.calls, 1);
  });

  testWidgets('leaving the screen stops the timer', (tester) async {
    harness.answerWith(orderPaymentFixture());
    final on = ValueNotifier<bool>(true);
    await pumpProbe(tester, on: on);
    expect(shown(tester), '1800');

    on.value = false;
    await tester.pump();
    await tester.pump();
    // Ends the test with no pending Timer or `testWidgets` fails it.
  });
}
