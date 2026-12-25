import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:posternung/features/payment/domain/repositories/payment_repository.dart';
import 'package:posternung/features/payment/domain/usecases/get_order_payment.dart';

import '../../../../support/payment_fixtures.dart';

class _MockRepository extends Mock implements PaymentRepository {}

void main() {
  test('asks the repository for exactly the order it was given', () async {
    final repository = _MockRepository();
    final payment = orderPaymentFixture();
    when(
      () => repository.getOrderPayment('order-x'),
    ).thenAnswer((_) async => payment);

    expect(await GetOrderPayment(repository)('order-x'), same(payment));
    verify(() => repository.getOrderPayment('order-x')).called(1);
    verifyNoMoreInteractions(repository);
  });
}
