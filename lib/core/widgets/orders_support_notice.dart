import 'package:flutter/material.dart';

import '../design_system/app_radius.dart';
import '../design_system/app_spacing.dart';
import '../strings/app_strings.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'copy_icon_button.dart';

/// Used by the orders tab (SCR-09 AC-4) and by every payment-page state the
/// buyer cannot move on from alone (SCR-08 AC-9) — the way to reach a human, in place of a "report a problem" button
/// (`ADR-0035` OD-2 / A7-D5). Plain text plus a copy button: there is no
/// `url_launcher`, and no screen to file a dispute on.
class OrdersSupportNotice extends StatelessWidget {
  const OrdersSupportNotice({
    super.key,
    this.margin = const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
  });

  /// The orders tab lays this out edge to edge and wants the inset; a screen
  /// that already pads its content passes [EdgeInsets.zero].
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: const EdgeInsets.only(left: AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.glassCardFill,
        border: Border.all(color: AppColors.glassCardBorder),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              AppStrings.ordersSupportNotice,
              style: AppTextStyles.statusBody,
            ),
          ),
          const CopyIconButton(
            value: AppStrings.supportLineId,
            tooltip: AppStrings.ordersCopyLineTooltip,
            confirmation: AppStrings.ordersCopyLineDone,
          ),
        ],
      ),
    );
  }
}
