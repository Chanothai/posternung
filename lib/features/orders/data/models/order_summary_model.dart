import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../../core/catalog/order_status.dart';
import '../../../../core/catalog/order_payment_status.dart';
import '../../domain/entities/order_summary.dart';

part 'order_summary_model.freezed.dart';
part 'order_summary_model.g.dart';

/// DTO for `OrderListItem` (`GET /orders`). Checked field by field against
/// `docs/api/openapi.yaml`: `total_amount` is a decimal **string** on the
/// wire (kept `String`); `status` and `payment_status` are decoded as raw
/// strings so an unknown/future value degrades in [toEntity] instead of
/// `fromJson` throwing a `TypeError` over one badge.
@freezed
abstract class OrderSummaryModel with _$OrderSummaryModel {
  const OrderSummaryModel._();

  const factory OrderSummaryModel({
    required String id,
    @JsonKey(name: 'order_no') required String orderNo,
    @JsonKey(name: 'poster_id') required String posterId,
    required String status,
    @JsonKey(name: 'total_amount') required String totalAmount,
    @JsonKey(name: 'item_title') required String itemTitle,
    @JsonKey(name: 'item_thumbnail_url') String? itemThumbnailUrl,
    @JsonKey(name: 'created_at') required DateTime createdAt,
    @JsonKey(name: 'payment_due_at') DateTime? paymentDueAt,
    @JsonKey(name: 'is_payment_overdue') required bool isPaymentOverdue,
    @JsonKey(name: 'payment_status') String? paymentStatus,
    @JsonKey(name: 'cancellation_reason') String? cancellationReason,
    String? carrier,
    @JsonKey(name: 'tracking_no') String? trackingNo,
    @JsonKey(name: 'shipped_at') DateTime? shippedAt,
  }) = _OrderSummaryModel;

  factory OrderSummaryModel.fromJson(Map<String, dynamic> json) =>
      _$OrderSummaryModelFromJson(json);

  OrderSummary toEntity() => OrderSummary(
    id: id,
    orderNo: orderNo,
    posterId: posterId,
    status: orderStatusFromApi(status),
    totalAmount: totalAmount,
    itemTitle: itemTitle,
    itemThumbnailUrl: itemThumbnailUrl,
    createdAt: createdAt,
    paymentDueAt: paymentDueAt,
    isPaymentOverdue: isPaymentOverdue,
    paymentStatus: orderPaymentStatusFromApi(paymentStatus),
    cancellationReason: cancellationReason,
    carrier: carrier,
    trackingNo: trackingNo,
    shippedAt: shippedAt,
  );
}
