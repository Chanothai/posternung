import 'package:flutter/material.dart';

import '../../../../core/design_system/app_radius.dart';
import '../../../../core/design_system/app_spacing.dart';
import '../../../../core/strings/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_section_card.dart';
import '../../../terms/presentation/screens/terms_screen.dart';

/// The point where the buyer accepts the terms of sale (SCR-08 AC-19,
/// `ADR-0038` D1): the "ฉบับทดลอง Closed Beta" badge, the **unticked**
/// checkbox, and the link to the terms page.
///
/// A card of its own, below the address card and apart from the privacy
/// link that sits inside it — the two are different things and must not
/// read as one (`ADR-0020` D2: the privacy notice has no consent control;
/// this is the only checkbox on the page).
///
/// Ticking is not optional, but the submit button is **not** greyed out
/// when it is missing: [showRequiredError] (set by the screen after a submit
/// attempt without a tick) puts the reason in words under the checkbox. A
/// silently disabled button would leave the buyer guessing.
class CheckoutTermsAcceptance extends StatelessWidget {
  const CheckoutTermsAcceptance({
    required this.accepted,
    required this.showRequiredError,
    required this.enabled,
    required this.onChanged,
    required this.onReadTerms,
    super.key,
  });

  final bool accepted;
  final bool showRequiredError;
  final bool enabled;
  final ValueChanged<bool> onChanged;
  final VoidCallback onReadTerms;

  @override
  Widget build(BuildContext context) {
    return AppSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const TermsBetaBadge(),
          const SizedBox(height: AppSpacing.sm),
          // A plain row, not `CheckboxListTile`: a `ListTile` inside the
          // section card's decorated box trips Material's "ink may be
          // invisible" assertion. The label is tappable too, and the pair is
          // one semantics node so a screen reader hears "label, checkbox".
          MergeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Checkbox(
                  value: accepted,
                  onChanged: enabled
                      ? (bool? v) => onChanged(v ?? false)
                      : null,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: enabled ? () => onChanged(!accepted) : null,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.sm,
                      ),
                      child: Text(
                        AppStrings.checkoutTermsCheckboxLabel,
                        style: AppTextStyles.bodyDescription.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (showRequiredError && !accepted)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              // `liveRegion`: a screen reader announces the reason when it
              // appears, instead of the buyer finding a button that "did
              // nothing". Same look as checkout's `_FailureBanner`
              // (`textPrimary` on `accentRedSoft`); red text on the wash is
              // 2.38:1.
              child: Semantics(
                liveRegion: true,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.accentRedSoft,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: AppColors.accentRed),
                  ),
                  child: Text(
                    AppStrings.checkoutTermsRequiredError,
                    style: AppTextStyles.cardSubtitle.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
          // A link in semantics terms, and a 48dp-high target.
          Semantics(
            link: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onReadTerms,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    AppStrings.checkoutTermsLinkText,
                    style: AppTextStyles.linkBold,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
