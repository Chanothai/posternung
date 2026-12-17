import 'package:freezed_annotation/freezed_annotation.dart';

import '../../domain/entities/paginated_orders.dart';
import 'order_summary_model.dart';

part 'paginated_orders_model.freezed.dart';
part 'paginated_orders_model.g.dart';

/// DTO for `PaginatedOrderList`.
@freezed
abstract class PaginatedOrdersModel with _$PaginatedOrdersModel {
  const PaginatedOrdersModel._();

  const factory PaginatedOrdersModel({
    required List<OrderSummaryModel> items,
    required int total,
    required int limit,
    required int offset,
  }) = _PaginatedOrdersModel;

  factory PaginatedOrdersModel.fromJson(Map<String, dynamic> json) =>
      _$PaginatedOrdersModelFromJson(json);

  PaginatedOrders toEntity() => PaginatedOrders(
    items: items.map((m) => m.toEntity()).toList(growable: false),
    total: total,
    limit: limit,
    offset: offset,
  );
}
