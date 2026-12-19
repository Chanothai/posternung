import 'package:flutter/material.dart';

import '../../../../core/design_system/app_radius.dart';
import '../../../../core/design_system/app_spacing.dart';
import '../../../../core/strings/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../domain/entities/order_display_status.dart';

/// The pill that names an order's state. Colour is a hint, never the only
/// signal — the label always says it in words.
class OrderStatusBadge extends StatelessWidget {
  const OrderStatusBadge({super.key, required this.status});

  final OrderDisplayStatus status;

  static String labelOf(OrderDisplayStatus status) => switch (status) {
    OrderDisplayStatus.awaitingPayment =>
      AppStrings.ordersStatusAwaitingPayment,
    OrderDisplayStatus.paymentOverdue => AppStrings.ordersStatusPaymentOverdue,
    OrderDisplayStatus.paymentReview => AppStrings.ordersStatusPaymentReview,
    OrderDisplayStatus.awaitingShipment =>
      AppStrings.ordersStatusAwaitingShipment,
    OrderDisplayStatus.paymentRejected =>
      AppStrings.ordersStatusPaymentRejected,
    OrderDisplayStatus.shipped => AppStrings.ordersStatusShipped,
    OrderDisplayStatus.completed => AppStrings.ordersStatusCompleted,
    OrderDisplayStatus.cancelled => AppStrings.ordersStatusCancelled,
    OrderDisplayStatus.refunded => AppStrings.ordersStatusRefunded,
    OrderDisplayStatus.disputed => AppStrings.ordersStatusDisputed,
    OrderDisplayStatus.other => AppStrings.ordersStatusOther,
  };

  /// A8-D6: accent = in progress / done · red = overdue / rejected (the two
  /// the buyer must act on) · grey = cancelled / refunded / disputed /
  /// unknown. Existing tokens only.
  static Color tintOf(OrderDisplayStatus status) => switch (status) {
    OrderDisplayStatus.awaitingPayment ||
    OrderDisplayStatus.paymentReview ||
    OrderDisplayStatus.awaitingShipment ||
    OrderDisplayStatus.shipped ||
    OrderDisplayStatus.completed => AppColors.accent,
    OrderDisplayStatus.paymentOverdue ||
    OrderDisplayStatus.paymentRejected => AppColors.accentRed,
    OrderDisplayStatus.cancelled ||
    OrderDisplayStatus.refunded ||
    OrderDisplayStatus.disputed ||
    OrderDisplayStatus.other => AppColors.placeholderGray,
  };

  /// Leading icon, A8-D6 — decoration: the label always says it in words.
  static IconData iconOf(OrderDisplayStatus status) => switch (status) {
    OrderDisplayStatus.awaitingPayment => Icons.schedule,
    OrderDisplayStatus.paymentOverdue => Icons.error_outline,
    OrderDisplayStatus.paymentReview => Icons.hourglass_top,
    OrderDisplayStatus.awaitingShipment => Icons.inventory_2_outlined,
    OrderDisplayStatus.paymentRejected => Icons.cancel_outlined,
    OrderDisplayStatus.shipped => Icons.local_shipping_outlined,
    OrderDisplayStatus.completed => Icons.check_circle_outline,
    OrderDisplayStatus.cancelled => Icons.block,
    OrderDisplayStatus.refunded => Icons.undo,
    OrderDisplayStatus.disputed => Icons.report_problem_outlined,
    OrderDisplayStatus.other => Icons.help_outline,
  };

  @override
  Widget build(BuildContext context) {
    final tint = tintOf(status);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.18),
        border: Border.all(color: tint),
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Icon(iconOf(status), size: 14, color: AppColors.textPrimary),
          ),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              labelOf(status),
              style: AppTextStyles.homeBadgeLabel.copyWith(
                fontSize: 12,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
