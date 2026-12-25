import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posternung/core/error/order_exception.dart';
import 'package:posternung/features/payment/domain/entities/order_payment.dart';
import 'package:posternung/features/payment/presentation/providers/order_payment_view_model.dart';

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
    // Still the old answer, not a spinner.
    expect(sub.read().hasValue, isTrue);
    expect(sub.read().isLoading, isFalse);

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
