import '../../../../core/error/order_exception.dart';
import '../../domain/entities/order_payment.dart';
import '../../domain/repositories/payment_repository.dart';
import '../datasources/payment_remote_data_source.dart';

class PaymentRepositoryImpl implements PaymentRepository {
  PaymentRepositoryImpl(this._remoteDataSource);

  final PaymentRemoteDataSource _remoteDataSource;

  @override
  Future<OrderPayment> getOrderPayment(String orderId) async {
    try {
      final model = await _remoteDataSource.getOrderPayment(orderId);
      return model.toEntity();
    } on OrderException {
      rethrow;
    } catch (_) {
      // Dropped on purpose — see `PaymentRemoteDataSource`: no error text
      // from this path reaches a log or a screen.
      throw const OrderException(code: 'payment_repo_get_unexpected');
    }
  }

  @override
  Future<OrderPayment> claimOrderPayment(String orderId) async {
    try {
      final model = await _remoteDataSource.claimOrderPayment(orderId);
      return model.toEntity();
    } on OrderException {
      rethrow;
    } catch (_) {
      // Dropped on purpose, same as above.
      throw const OrderException(code: 'payment_repo_claim_unexpected');
    }
  }
}
