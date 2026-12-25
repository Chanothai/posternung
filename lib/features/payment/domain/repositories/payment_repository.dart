import '../entities/order_payment.dart';

abstract class PaymentRepository {
  /// `GET /orders/{order_id}/payment` — read-only, the caller's own order.
  /// Throws `OrderException` on failure (404 `ORDER_NOT_FOUND` and 503
  /// `PAYMENT_DESTINATION_NOT_CONFIGURED` included — they are answers the
  /// screen has a face for, not transport failures).
  Future<OrderPayment> getOrderPayment(String orderId);

  /// `POST /orders/{order_id}/payment/claim` — "ฉันโอนแล้ว". No body; the
  /// answer is the order's payment as it stands afterwards. Safe to repeat
  /// (A12-D2). Throws `OrderException`: 404 `ORDER_NOT_FOUND`, 409
  /// `ORDER_TRANSITION_NOT_ALLOWED`, 429 `PAYMENT_CLAIM_RATE_LIMITED`, or a
  /// transport code.
  Future<OrderPayment> claimOrderPayment(String orderId);
}
