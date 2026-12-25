import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../../core/catalog/order_payment_status.dart';
import '../../../../core/catalog/order_status.dart';
import '../../domain/entities/order_payment.dart';
import 'bank_transfer_model.dart';

part 'order_payment_model.freezed.dart';
part 'order_payment_model.g.dart';

/// DTO for `OrderPaymentResponse`. Checked field by field against
/// `docs/api/openapi.yaml` (all nine are `required`):
/// `order_id` uuid string · `order_no` string · `status` `OrderStatus`
/// (decoded as a raw string so an unknown value degrades in [toEntity]
/// instead of `fromJson` throwing) · `total_amount` decimal **string** (not
/// a number — the SCR-05 `price` lesson) · `payment_due_at` `date-time |
/// null` · `is_payment_overdue` bool · `bank_transfer` object `| null`.
///
/// `payment_status` `PaymentStatus | null` (decoded as a raw string, like
/// `status`, so a value this build does not know degrades to "no status" in
/// [toEntity] instead of throwing) · `cancellation_reason` `string | null`
/// (`ADR-0035` A12-D4 — the same meaning as on `GET /orders`).
@freezed
abstract class OrderPaymentModel with _$OrderPaymentModel {
  const OrderPaymentModel._();

  const factory OrderPaymentModel({
    @JsonKey(name: 'order_id') required String orderId,
    @JsonKey(name: 'order_no') required String orderNo,
    required String status,
    @JsonKey(name: 'total_amount') required String totalAmount,
    @JsonKey(name: 'payment_due_at') required DateTime? paymentDueAt,
    @JsonKey(name: 'is_payment_overdue') required bool isPaymentOverdue,
    @JsonKey(name: 'payment_status') required String? paymentStatus,
    @JsonKey(name: 'cancellation_reason') required String? cancellationReason,
    @JsonKey(name: 'bank_transfer') required BankTransferModel? bankTransfer,
    // Not on the wire — the response's `Date` header, filled in by the data
    // source after `fromJson`. Same mechanism as `ReservationModel`.
    @JsonKey(includeFromJson: false, includeToJson: false)
    DateTime? serverReceivedAt,
  }) = _OrderPaymentModel;

  factory OrderPaymentModel.fromJson(Map<String, dynamic> json) =>
      _$OrderPaymentModelFromJson(json);

  OrderPayment toEntity() => OrderPayment(
    orderId: orderId,
    orderNo: orderNo,
    status: orderStatusFromApi(status),
    totalAmount: totalAmount,
    paymentDueAt: paymentDueAt,
    isPaymentOverdue: isPaymentOverdue,
    paymentStatus: orderPaymentStatusFromApi(paymentStatus),
    cancellationReason: cancellationReason,
    bankTransfer: bankTransfer?.toEntity(),
    serverReceivedAt: serverReceivedAt,
  );
}
