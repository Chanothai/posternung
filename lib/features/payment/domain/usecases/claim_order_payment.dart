import '../entities/order_payment.dart';
import '../repositories/payment_repository.dart';

class ClaimOrderPayment {
  const ClaimOrderPayment(this._repository);

  final PaymentRepository _repository;

  Future<OrderPayment> call(String orderId) =>
      _repository.claimOrderPayment(orderId);
}
