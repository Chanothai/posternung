import 'package:flutter/material.dart';

import '../../../../core/design_system/app_spacing.dart';
import '../../../../core/strings/app_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_section_card.dart';
import '../../../../core/widgets/orders_support_notice.dart';

/// The payable page when it can no longer vouch for what it holds: the clock
/// is at zero and the server has not said "overdue", or the last reload
/// failed (`ADR-0035` A12-D6).
///
/// 🔴 Takes **no payment data at all** — not the account, not the amount —
/// so it cannot show them: the constructor is the guarantee. It does not say
/// the order timed out (only the server does) and it ends with the LINE
/// notice, like every face the buyer cannot move on from alone.
class PaymentCheckingView extends StatelessWidget {
  const PaymentCheckingView({super.key, required this.onRetry});

  /// `null` while a request is already on its way: the button greys out
  /// instead of stacking a second ask (critic round 2, N-7).
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Center(child: CircularProgressIndicator()),
        const SizedBox(height: AppSpacing.lg),
        AppSectionCard(
          child: Text(
            AppStrings.paymentCheckingNotice,
            style: AppTextStyles.statusBody,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        OutlinedButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text(AppStrings.ordersErrorRetryCta),
        ),
        const SizedBox(height: AppSpacing.lg),
        const OrdersSupportNotice(margin: EdgeInsets.zero),
      ],
    );
  }
}
