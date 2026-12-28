import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart' show addTearDown;
import 'package:mocktail/mocktail.dart';
import 'package:posternung/core/error/order_exception.dart';
import 'package:posternung/features/payment/domain/entities/order_payment.dart';
import 'package:posternung/features/payment/domain/repositories/payment_repository.dart';
import 'package:posternung/features/payment/presentation/providers/payment_providers.dart';

import 'manual_stopwatch.dart';

class MockPaymentRepository extends Mock implements PaymentRepository {}

/// The two things a payment-page test controls: what the API answers, and
/// the stopwatch every answer is anchored on.
///
/// `flutter_test`'s fake clock moves `Timer`s but not `Stopwatch.elapsed`,
/// so a test advances the countdown by setting [clock] and pumping a second.
class PaymentHarness {
  PaymentHarness() : repository = MockPaymentRepository() {
    registerFallbackValue('');
  }

  final MockPaymentRepository repository;

  /// Each answer gets its own stopwatch (a reload re-anchors); [clocks] keeps
  /// them in order of creation and [clock] is the latest.
  final List<ManualStopwatch> clocks = <ManualStopwatch>[];
  ManualStopwatch get clock => clocks.last;

  /// How many times the API was asked.
  int calls = 0;

  void answer(Future<OrderPayment> Function() next) =>
      when(() => repository.getOrderPayment(any())).thenAnswer((_) {
        calls++;
        return next();
      });

  /// How many times the claim endpoint was called.
  int claimCalls = 0;

  void claimAnswer(Future<OrderPayment> Function() next) =>
      when(() => repository.claimOrderPayment(any())).thenAnswer((_) {
        claimCalls++;
        return next();
      });

  void claimAnswerWith(OrderPayment payment) =>
      claimAnswer(() async => payment);

  void claimFails(String code) =>
      claimAnswer(() async => throw OrderException(code: code));

  void answerWith(OrderPayment payment) => answer(() async => payment);

  void answerSequence(List<OrderPayment> payments) {
    var i = 0;
    answer(() async => payments[i < payments.length ? i++ : i - 1]);
  }

  ManualStopwatch _newClock() {
    final watch = ManualStopwatch();
    clocks.add(watch);
    return watch;
  }

  /// [child] inside a `ProviderScope` whose payment providers are the fakes.
  /// (Riverpod 3 does not export `Override`, so the list is built here and
  /// never handed around.)
  Widget scope(Widget child) => ProviderScope(
    overrides: [
      paymentRepositoryProvider.overrideWithValue(repository),
      paymentStopwatchFactoryProvider.overrideWithValue(_newClock),
    ],
    child: child,
  );

  /// A bare container, for tests of providers with no widget tree.
  ProviderContainer container() {
    final c = ProviderContainer(
      overrides: [
        paymentRepositoryProvider.overrideWithValue(repository),
        paymentStopwatchFactoryProvider.overrideWithValue(_newClock),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }
}
