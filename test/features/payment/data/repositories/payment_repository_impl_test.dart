import 'package:flutter_test/flutter_test.dart';
import 'package:posternung/core/catalog/order_payment_status.dart';
import 'package:posternung/core/catalog/order_status.dart';
import 'package:mocktail/mocktail.dart';
import 'package:posternung/core/error/order_exception.dart';
import 'package:posternung/features/payment/data/datasources/payment_remote_data_source.dart';
import 'package:posternung/features/payment/data/models/order_payment_model.dart';
import 'package:posternung/features/payment/data/repositories/payment_repository_impl.dart';

import '../../../../support/payment_fixtures.dart';

class _MockSource extends Mock implements PaymentRemoteDataSource {}

void main() {
  late _MockSource source;
  late PaymentRepositoryImpl repository;

  setUp(() {
    source = _MockSource();
    repository = PaymentRepositoryImpl(source);
  });

  test('maps the DTO to the entity, server clock included', () async {
    when(() => source.getOrderPayment('o1')).thenAnswer(
      (_) async => OrderPaymentModel.fromJson(
        orderPaymentJson(),
      ).copyWith(serverReceivedAt: fixtureServerNow),
    );
    final payment = await repository.getOrderPayment('o1');
    expect(payment.bankTransfer!.accountNo, '1111111111');
    expect(payment.remainingAtReceipt, const Duration(minutes: 30));
  });

  test(
    'an OrderException passes through unchanged (404/503 are answers)',
    () async {
      const error = OrderException(code: 'ORDER_NOT_FOUND');
      when(() => source.getOrderPayment(any())).thenThrow(error);
      expect(() => repository.getOrderPayment('o1'), throwsA(same(error)));
    },
  );

  test('anything else becomes a fixed-code OrderException with no text from '
      'the original error', () async {
    when(
      () => source.getOrderPayment(any()),
    ).thenThrow(StateError('account ${bankSetA.accountNo}'));
    Object? caught;
    try {
      await repository.getOrderPayment('o1');
    } catch (e) {
      caught = e;
    }
    final e = caught as OrderException;
    expect(e.code, 'payment_repo_get_unexpected');
    expect(e.debugDetail, isNull);
    expect('$e', isNot(contains(bankSetA.accountNo)));
  });

  group('claimOrderPayment', () {
    test('maps the answer to the entity, payment_status included', () async {
      when(() => source.claimOrderPayment('o1')).thenAnswer(
        (_) async => OrderPaymentModel.fromJson(
          orderPaymentJson(
            status: 'PAYMENT_REVIEW',
            paymentStatus: 'CLAIMED',
            bankTransfer: null,
          ),
        ),
      );
      final payment = await repository.claimOrderPayment('o1');
      expect(payment.status, OrderStatus.paymentReview);
      expect(payment.paymentStatus, OrderPaymentStatus.claimed);
      expect(payment.bankTransfer, isNull);
      verifyNever(() => source.getOrderPayment(any()));
    });

    test('an OrderException passes through unchanged', () {
      const error = OrderException(code: 'PAYMENT_CLAIM_RATE_LIMITED');
      when(() => source.claimOrderPayment(any())).thenThrow(error);
      expect(() => repository.claimOrderPayment('o1'), throwsA(same(error)));
    });

    test('anything else becomes a fixed-code OrderException with no text from '
        'the original error', () async {
      when(
        () => source.claimOrderPayment(any()),
      ).thenThrow(StateError('account ${bankSetA.accountNo}'));
      Object? caught;
      try {
        await repository.claimOrderPayment('o1');
      } catch (e) {
        caught = e;
      }
      final e = caught as OrderException;
      expect(e.code, 'payment_repo_claim_unexpected');
      expect(e.debugDetail, isNull);
      expect('$e', isNot(contains(bankSetA.accountNo)));
    });
  });
}
