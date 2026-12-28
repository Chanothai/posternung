import 'package:flutter/material.dart';

import '../../../../core/design_system/app_spacing.dart';
import '../../../../core/strings/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/app_section_card.dart';
import '../../../poster/domain/entities/poster_detail.dart';

/// The order summary block (SCR-07 AC-3/AC-1, BUSINESS_RULES.md BR-B3) —
/// poster snapshot (title, price) from `CheckoutFlowState.posterSnapshot`
/// plus a shipping-fee row that is **always ฿0** in Closed Beta, with the
/// owner's exact wording for why. No live `GET /posters/{id}` here — this is
/// a snapshot, not a fresh read.
///
/// 🔴 F3 — the product price row (`formatThbPrice(poster.price)`, same
/// helper every other poster-listing screen uses) was missing entirely
/// before this fix: the widget showed the title and a shipping-fee row, but
/// never the price BR-B3 requires the checkout page to show.
class CheckoutOrderSummary extends StatelessWidget {
  const CheckoutOrderSummary({required this.poster, super.key});

  final PosterDetail poster;

  @override
  Widget build(BuildContext context) {
    return AppSectionCard(
      title: AppStrings.checkoutSummaryTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            poster.title,
            style: AppTextStyles.bodyDescription.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _SummaryRow(
            label: AppStrings.checkoutSummaryProductPriceLabel,
            value: formatThbPrice(poster.price),
          ),
          const SizedBox(height: AppSpacing.sm),
          const _SummaryRow(
            label: AppStrings.checkoutSummaryShippingFeeLabel,
            value: AppStrings.checkoutSummaryShippingFeeFree,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            AppStrings.checkoutSummaryShippingNote,
            style: AppTextStyles.cardSubtitle,
          ),
        ],
      ),
    );
  }
}

/// One label/value line. Both sides may wrap: at a 320dp-wide screen with the
/// system font at 2.0x a bare `Row` of two `Text`s overflows horizontally, so
/// the label takes the room left over and the value is right-aligned in what
/// it needs (`Flexible`, not `Expanded`, so a short value stays at the edge).
class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(label, style: AppTextStyles.cardSubtitle)),
        const SizedBox(width: AppSpacing.md),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: AppTextStyles.cardSubtitle,
          ),
        ),
      ],
    );
  }
}
