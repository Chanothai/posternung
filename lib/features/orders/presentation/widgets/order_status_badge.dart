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
    OrderDisplayStatus.other => AppStrings.ordersStatusOther,
  };

  Color get _tint => switch (status) {
    OrderDisplayStatus.paymentOverdue ||
    OrderDisplayStatus.paymentRejected => AppColors.accentRed,
    OrderDisplayStatus.other => AppColors.placeholderGray,
    _ => AppColors.accent,
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: _tint.withValues(alpha: 0.18),
        border: Border.all(color: _tint),
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Text(
        labelOf(status),
        style: AppTextStyles.homeBadgeLabel.copyWith(
          fontSize: 12,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }
}
