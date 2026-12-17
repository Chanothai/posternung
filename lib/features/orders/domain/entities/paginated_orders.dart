import 'order_summary.dart';

class PaginatedOrders {
  const PaginatedOrders({
    required this.items,
    required this.total,
    required this.limit,
    required this.offset,
  });

  final List<OrderSummary> items;
  final int total;
  final int limit;
  final int offset;

  /// The server holds more orders than this page shows — the list is capped
  /// (no paging UI in the small version), so the screen says so.
  bool get isTruncated => total > items.length;
}
