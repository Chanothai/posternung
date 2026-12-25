import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design_system/app_spacing.dart';
import '../../../../core/strings/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../providers/order_payment_claim_view_model.dart';
import '../state/order_payment_claim_state.dart';

/// "ฉันโอนแล้ว" and what the last press said, if it failed.
///
/// 🔴 Only the faces where [paymentCanClaim] holds put this on screen —
/// the screen decides, not this widget; it has no idea what the order's
/// status is. It owns the three states of the button: ready, "กำลังแจ้ง"
/// (the same label with a spinner, and **no** `onPressed` — a second press
/// cannot start a second request), and ready again with the reason it did not
/// work. The wording of the 429 is the owner's; the other failure says only
/// that it did not go through and that pressing again is fine.
class PaymentClaimSection extends ConsumerWidget {
  const PaymentClaimSection({super.key, required this.orderId});

  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(orderPaymentClaimViewModelProvider(orderId));
    final submitting = state is PaymentClaimSubmitting;
    final message = switch (state) {
      PaymentClaimFailed(:final failure) => switch (failure) {
        PaymentClaimFailure.rateLimited => AppStrings.paymentClaimRateLimited,
        PaymentClaimFailure.failed => AppStrings.paymentClaimFailed,
      },
      PaymentClaimIdle() || PaymentClaimSubmitting() => null,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (message != null) ...[
          Semantics(
            liveRegion: true,
            child: Text(
              message,
              style: AppTextStyles.statusBody.copyWith(
                color: AppColors.accentRed,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        ElevatedButton(
          onPressed: submitting
              ? null
              : () => ref
                    .read(orderPaymentClaimViewModelProvider(orderId).notifier)
                    .submit(),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (submitting) ...[
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: AppSpacing.sm),
              ],
              const Flexible(child: Text(AppStrings.paymentClaimCta)),
            ],
          ),
        ),
      ],
    );
  }
}
