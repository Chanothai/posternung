import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/assets/app_images.dart';
import '../../../../core/design_system/app_radius.dart';
import '../../../../core/design_system/app_spacing.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/strings/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/catalog/order_display_status.dart';
import '../../domain/entities/order_summary.dart';
import '../../../../core/widgets/copy_icon_button.dart';
import '../../../../core/widgets/order_status_badge.dart';

/// Key for tests: the stand-in shown when there is no usable image.
const Key orderThumbnailPlaceholderKey = Key('order-thumbnail-placeholder');

/// One order in the list (SCR-09 AC-1, laid out per Figma `7:1782` — A8-D6):
/// a header row (order number + copy · order date), a divider, then
/// thumbnail · title · total · status badge — plus the notes each status owes
/// the buyer (`ADR-0035` A7-D7, A8-D2/D3).
///
/// 🔴 Closed set of things to press: the copy buttons, and — only while the
/// order is waiting for payment, overdue included (`ADR-0035` A12-D6) —
/// "ไปชำระเงิน" to `/orders/<id>/payment`. No "report a problem", no
/// "received" — those are `ADR-0035` OD-2 / out of this round.
class OrderCard extends StatelessWidget {
  const OrderCard({super.key, required this.order});

  final OrderSummary order;

  @override
  Widget build(BuildContext context) {
    final display = orderDisplayStatusOf(
      status: order.status,
      paymentStatus: order.paymentStatus,
      isPaymentOverdue: order.isPaymentOverdue,
    );

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.glassCardFill,
        border: Border.all(color: AppColors.glassCardBorder),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Full-width Wrap (a loose one shrinks to its content, so
          // spaceBetween would have nothing to spread), not Row: on a narrow
          // phone or large text scale the date drops to its own line instead
          // of squeezing the copy button (which must stay pressable).
          SizedBox(
            width: double.infinity,
            child: Wrap(
              spacing: AppSpacing.sm,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        order.orderNo,
                        style: AppTextStyles.homePosterTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    CopyIconButton(
                      value: order.orderNo,
                      tooltip: AppStrings.ordersCopyOrderNoTooltip,
                      confirmation: AppStrings.ordersCopyOrderNoDone,
                    ),
                  ],
                ),
                Text(
                  formatThaiDate(order.createdAt),
                  style: AppTextStyles.homePosterSubtitle,
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.glassCardBorder),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Thumbnail(url: order.itemThumbnailUrl),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.itemTitle,
                      style: AppTextStyles.homePosterSubtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      formatThbDecimal(order.totalAmount),
                      style: AppTextStyles.homePosterPrice,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OrderStatusBadge(status: display),
                    ),
                    ..._notes(display),
                  ],
                ),
              ),
            ],
          ),
          if (_canPay(display)) ...[
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                // By name + path parameter: the id is encoded for us and
                // nothing rides in `extra` (SCR-08 AC-18).
                onPressed: () => context.pushNamed(
                  AppRoutes.orderPaymentName,
                  pathParameters: {AppRoutes.orderIdParam: order.id},
                ),
                child: const Text(AppStrings.paymentEntryCta),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 🔴 The one list of statuses with a way in. Overdue is in it on purpose:
  /// the page still lets the buyer say "ฉันโอนแล้ว" (A12-D3). A rejected,
  /// cancelled, shipped… order has no payment left to make.
  static bool _canPay(OrderDisplayStatus display) => switch (display) {
    OrderDisplayStatus.awaitingPayment ||
    OrderDisplayStatus.paymentOverdue => true,
    OrderDisplayStatus.paymentReview ||
    OrderDisplayStatus.awaitingShipment ||
    OrderDisplayStatus.paymentRejected ||
    OrderDisplayStatus.shipped ||
    OrderDisplayStatus.completed ||
    OrderDisplayStatus.cancelled ||
    OrderDisplayStatus.refunded ||
    OrderDisplayStatus.disputed ||
    OrderDisplayStatus.other => false,
  };

  List<Widget> _notes(OrderDisplayStatus display) {
    final shippedAt = order.shippedAt;
    // A8-D2: any status that carries `shipped_at` says when it left.
    final shippedLine = shippedAt == null
        ? null
        : _Note(
            '${AppStrings.ordersShippedAtPrefix}${formatThaiDate(shippedAt)}',
          );

    switch (display) {
      case OrderDisplayStatus.awaitingPayment:
        // A8-D3: a display value — never compared with the device clock.
        final due = order.paymentDueAt;
        return [
          if (due != null)
            _Note('${AppStrings.ordersPayByPrefix}${formatThaiDateTime(due)}'),
          ?shippedLine,
        ];
      case OrderDisplayStatus.paymentOverdue:
        // 🔴 Not cancelled *yet* — the note says it will be (A13-D5), never
        // that it was.
        return [const _Note(AppStrings.ordersOverdueNote), ?shippedLine];
      case OrderDisplayStatus.paymentRejected:
        final reason = order.cancellationReason;
        return [
          // Verbatim: the admin's text is what the buyer reads (A7-D2).
          if (reason != null && reason.trim().isNotEmpty)
            _Note('${AppStrings.ordersRejectedReasonPrefix}$reason'),
          ?shippedLine,
        ];
      case OrderDisplayStatus.shipped:
      case OrderDisplayStatus.completed:
        return [
          ..._trackingRows(),
          ?shippedLine,
          const _Note(AppStrings.ordersShippedProblemNote),
        ];
      case OrderDisplayStatus.disputed:
        // A8-D2: tracking + ship date, no 7-day notice.
        return [..._trackingRows(), ?shippedLine];
      case OrderDisplayStatus.paymentReview:
      case OrderDisplayStatus.awaitingShipment:
      case OrderDisplayStatus.cancelled:
      case OrderDisplayStatus.refunded:
      case OrderDisplayStatus.other:
        // CANCELLED/REFUNDED never show `cancellation_reason` (A8-D1).
        return [?shippedLine];
    }
  }

  List<Widget> _trackingRows() {
    final carrier = order.carrier;
    final tracking = order.trackingNo;
    return [
      if (carrier != null && carrier.isNotEmpty)
        _Note('${AppStrings.ordersCarrierPrefix}$carrier'),
      if (tracking != null && tracking.isNotEmpty)
        Row(
          children: [
            Expanded(
              child: Text(
                '${AppStrings.ordersTrackingPrefix}$tracking',
                style: AppTextStyles.statusBody,
              ),
            ),
            CopyIconButton(
              value: tracking,
              tooltip: AppStrings.ordersCopyTrackingTooltip,
              confirmation: AppStrings.ordersCopyTrackingDone,
            ),
          ],
        ),
    ];
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.xs),
    child: Text(text, style: AppTextStyles.statusBody),
  );
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.url});

  final String? url;

  static const double _width = 64;
  static const double _height = 96; // 2:3 — the poster aspect ratio.

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.xs),
      child: SizedBox(
        width: _width,
        height: _height,
        child: url == null
            ? const _Placeholder()
            // The URL is the one frozen at order time and can go stale —
            // a broken image is a normal outcome, not an error.
            : Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) =>
                    const _Placeholder(),
                loadingBuilder: (context, child, progress) =>
                    progress == null ? child : const _Placeholder(),
              ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: orderThumbnailPlaceholderKey,
      color: AppColors.posterPlaceholderFill,
      child: Center(
        child: SvgPicture.asset(
          AppImages.posterPlaceholderIcon,
          width: 28,
          height: 28,
        ),
      ),
    );
  }
}
