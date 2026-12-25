import 'package:flutter_test/flutter_test.dart';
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
}
