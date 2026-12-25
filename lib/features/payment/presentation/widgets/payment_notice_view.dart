import 'package:flutter/material.dart';

import '../../../../core/catalog/order_display_status.dart';
import '../../../../core/design_system/app_spacing.dart';
import '../../../../core/strings/app_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_section_card.dart';
import '../../../../core/widgets/copy_icon_button.dart';
import '../../../../core/widgets/order_status_badge.dart';
import '../../../../core/widgets/orders_support_notice.dart';

/// Every face of the page where the buyer cannot pay: timed out, no account
/// to show, waiting for the shop to check, or any other status.
///
/// 🔴 Always ends with the LINE notice (`ADR-0035` A7-D5, SCR-08 AC-9) —
/// these are exactly the states a buyer cannot move forward from alone — and
/// never shows an account number, an amount to transfer or anything that
/// reads as an invitation to pay: the server has stopped offering the
/// account (A11-D4) and this widget has nothing to show even if it wanted to.
class PaymentNoticeView extends StatelessWidget {
  const PaymentNoticeView({
    super.key,
    required this.orderNo,
    required this.status,
    this.message,
  });

  /// `null` when the answer was a 503, which carries no order data.
  final String? orderNo;

  /// The badge, in the words `ADR-0035` A7-D7 already settled.
  final OrderDisplayStatus status;

  /// The owner-approved sentence for this state, or `null` when the badge
  /// plus the LINE notice is all there is to say.
  final String? message;

  @override
  Widget build(BuildContext context) {
    final message = this.message;
    final orderNo = this.orderNo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: OrderStatusBadge(status: status),
        ),
        if (orderNo != null) ...[
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: Text(orderNo, style: AppTextStyles.homePosterTitle),
              ),
              CopyIconButton(
                value: orderNo,
                tooltip: AppStrings.ordersCopyOrderNoTooltip,
                confirmation: AppStrings.ordersCopyOrderNoDone,
              ),
            ],
          ),
        ],
        if (message != null) ...[
          const SizedBox(height: AppSpacing.md),
          AppSectionCard(child: Text(message, style: AppTextStyles.statusBody)),
        ],
        const SizedBox(height: AppSpacing.lg),
        // The screen already pads its content, so no second inset.
        const OrdersSupportNotice(margin: EdgeInsets.zero),
      ],
    );
  }
}
