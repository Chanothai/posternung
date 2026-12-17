import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/assets/app_images.dart';
import '../../../../core/design_system/app_radius.dart';
import '../../../../core/design_system/app_spacing.dart';
import '../../../../core/strings/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../domain/entities/order_display_status.dart';
import '../../domain/entities/order_summary.dart';
import 'copy_icon_button.dart';
import 'order_status_badge.dart';

/// Key for tests: the stand-in shown when there is no usable image.
const Key orderThumbnailPlaceholderKey = Key('order-thumbnail-placeholder');

/// One order in the list (SCR-09 AC-1): thumbnail · order number (+ copy) ·
/// date · status badge · total — plus the one note each status owes the
/// buyer (`ADR-0035` A7-D7).
///
/// 🔴 Closed set of things to press: the copy buttons. No "report a
/// problem", no "received" — those are `ADR-0035` OD-2 / out of this round.
class OrderCard extends StatelessWidget {
  const OrderCard({super.key, required this.order});

  final OrderSummary order;

  /// Local calendar date, `dd/MM/yyyy`. Display only — the date plays no
  /// part in deciding any status.
  static String formatDate(DateTime value) {
    final local = value.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}/${local.year}';
  }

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
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Thumbnail(url: order.itemThumbnailUrl),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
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
                  order.itemTitle,
                  style: AppTextStyles.homePosterSubtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  formatDate(order.createdAt),
                  style: AppTextStyles.homePosterSubtitle,
                ),
                const SizedBox(height: AppSpacing.sm),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OrderStatusBadge(status: display),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  formatThbDecimal(order.totalAmount),
                  style: AppTextStyles.homePosterPrice,
                ),
                ..._notes(display),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _notes(OrderDisplayStatus display) {
    switch (display) {
      case OrderDisplayStatus.paymentOverdue:
        // 🔴 A7-D3: nothing was cancelled or released — say only that.
        return const [_Note(AppStrings.ordersOverdueNote)];
      case OrderDisplayStatus.paymentRejected:
        final reason = order.cancellationReason?.trim();
        if (reason == null || reason.isEmpty) return const [];
        // Verbatim: the admin's text is what the buyer reads (A7-D2).
        return [_Note('${AppStrings.ordersRejectedReasonPrefix}$reason')];
      case OrderDisplayStatus.shipped:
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
          const _Note(AppStrings.ordersShippedProblemNote),
        ];
      case OrderDisplayStatus.awaitingPayment:
      case OrderDisplayStatus.paymentReview:
      case OrderDisplayStatus.awaitingShipment:
      case OrderDisplayStatus.other:
        return const [];
    }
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
