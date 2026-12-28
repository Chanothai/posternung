import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design_system/app_radius.dart';
import '../../../../core/design_system/app_spacing.dart';
import '../../../../core/router/app_navigation.dart';
import '../../../../core/strings/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/gradient_background.dart';
import '../providers/terms_providers.dart';
import '../terms_content.dart';

/// `/terms` (SCR-08 slice T, `ADR-0038` D4). The terms of sale the buyer
/// accepts on `/checkout`. Public, same shape as `PrivacyScreen`: a static
/// page with a back button, a badge, a title and headed sections.
///
/// 🔴 The "ฉบับทดลอง Closed Beta" badge is part of the rendered page
/// (`ADR-0038` D4 / `ADR-0035` A5-D3), as is the version number — the buyer
/// is told which edition they are accepting. Both come from
/// `termsDocumentProvider` — the same document the order's `terms_version`
/// is taken from — never from constructor arguments, so the route cannot
/// show anything but what the order will name.
///
/// This page has no consent control of its own: acceptance happens on
/// `/checkout`, and the privacy notice stays a separate page with no
/// checkbox at all (`ADR-0020` D2).
class TermsScreen extends ConsumerWidget {
  const TermsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TermsDocument document = ref.watch(termsDocumentProvider);
    final String version = document.version;
    final List<TermsSection> sections = document.sections;
    return Scaffold(
      backgroundColor: AppColors.surfaceDark,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const AppGradientBackground(),
          SafeArea(
            child: Column(
              children: [
                const _AppBar(),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    children: [
                      const TermsBetaBadge(),
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        AppStrings.termsPageTitle,
                        style: AppTextStyles.authCardHeading,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        '${AppStrings.termsVersionLabelPrefix}$version',
                        style: AppTextStyles.cardSubtitle,
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      for (final TermsSection section in sections)
                        _Section(section),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "ฉบับทดลอง Closed Beta" — shown on this page and beside the checkbox on
/// `/checkout`, so the buyer sees it at the point of accepting (AC-19).
class TermsBetaBadge extends StatelessWidget {
  const TermsBetaBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: AppColors.accentRedSoft,
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: Border.all(color: AppColors.accentRed),
        ),
        child: Text(
          AppStrings.termsBetaBadge,
          // `textPrimary` on the soft red wash — the same pairing as
          // checkout's `_FailureBanner`. `accentRed` text on this wash is
          // 2.16:1; the red stays on the border only.
          style: AppTextStyles.statusActionLabel.copyWith(
            color: AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _AppBar extends StatelessWidget {
  const _AppBar();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Row(
        children: [
          IconButton(
            // Same reasoning as `PrivacyScreen`: a deep link leaves nothing
            // to pop.
            onPressed: () => context.popOrGoHome(),
            tooltip: AppStrings.checkoutBackButtonTooltip,
            icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.section);

  final TermsSection section;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(section.heading, style: AppTextStyles.authCardHeading),
          const SizedBox(height: AppSpacing.sm),
          for (final String paragraph in section.body)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Text(paragraph, style: AppTextStyles.cardSubtitle),
            ),
        ],
      ),
    );
  }
}
