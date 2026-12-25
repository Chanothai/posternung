import '../entities/order_payment.dart';

abstract class PaymentRepository {
  /// `GET /orders/{order_id}/payment` — read-only, the caller's own order.
  /// Throws `OrderException` on failure (404 `ORDER_NOT_FOUND` and 503
  /// `PAYMENT_DESTINATION_NOT_CONFIGURED` included — they are answers the
  /// screen has a face for, not transport failures).
  Future<OrderPayment> getOrderPayment(String orderId);
}
