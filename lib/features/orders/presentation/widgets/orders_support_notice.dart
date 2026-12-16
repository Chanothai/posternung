import 'package:flutter/material.dart';

import '../../../../core/design_system/app_radius.dart';
import '../../../../core/design_system/app_spacing.dart';
import '../../../../core/strings/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import 'copy_icon_button.dart';

/// AC-4 — the way to reach a human, in place of a "report a problem" button
/// (`ADR-0035` OD-2 / A7-D5). Plain text plus a copy button: there is no
/// `url_launcher`, and no screen to file a dispute on.
class OrdersSupportNotice extends StatelessWidget {
  const OrdersSupportNotice({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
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
