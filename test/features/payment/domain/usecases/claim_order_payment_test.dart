import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:posternung/features/payment/domain/repositories/payment_repository.dart';
import 'package:posternung/features/payment/domain/usecases/claim_order_payment.dart';

import '../../../../support/payment_fixtures.dart';

class _MockRepository extends Mock implements PaymentRepository {}

void main() {
  test('claims exactly the order it was given — and reads nothing', () async {
    final repository = _MockRepository();
    final payment = orderPaymentFixture();
    when(
      () => repository.claimOrderPayment('order-x'),
    ).thenAnswer((_) async => payment);

    expect(await ClaimOrderPayment(repository)('order-x'), same(payment));
    verify(() => repository.claimOrderPayment('order-x')).called(1);
    verifyNoMoreInteractions(repository);
  });
}
