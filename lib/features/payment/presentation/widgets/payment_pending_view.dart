import 'package:flutter/material.dart';

import '../../../../core/design_system/app_spacing.dart';
import '../../../../core/strings/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/countdown_formatter.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/app_section_card.dart';
import '../../../../core/widgets/copy_icon_button.dart';
import '../../domain/entities/bank_transfer_details.dart';
import '../../domain/entities/order_payment.dart';
import '../payment_number_format.dart';
import 'payment_copy_row.dart';

/// The page while the buyer can pay: how long is left, the order number to
/// put in the transfer memo, the exact amount, and the shop's account.
///
/// 🔴 Nothing here is a constant. The account, the holder's name, the amount
/// and the order number are all read off [payment] (`BR-P11`, SCR-08
/// AC-11/12); there is no card form, no method picker and no QR — the shop
/// takes a bank transfer and that is all this page offers (AC-1, `ADR-0029`
/// A3).
class PaymentPendingView extends StatelessWidget {
  const PaymentPendingView({
    super.key,
    required this.payment,
    required this.bank,
    required this.remaining,
  });

  final OrderPayment payment;
  final BankTransferDetails bank;

  /// `null` when the server's clock was not available — then there is no
  /// honest number to show and the row is simply absent.
  final Duration? remaining;

  @override
  Widget build(BuildContext context) {
    final remaining = this.remaining;
    final promptpay = bank.promptpayId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (remaining != null) ...[
          _CountdownRow(remaining: remaining),
          const SizedBox(height: AppSpacing.lg),
        ],
        Text(AppStrings.paymentHeldNotice, style: AppTextStyles.statusBody),
        const SizedBox(height: AppSpacing.lg),
        AppSectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      payment.orderNo,
                      style: AppTextStyles.authCardHeading,
                    ),
                  ),
                  CopyIconButton(
                    value: payment.orderNo,
                    tooltip: AppStrings.ordersCopyOrderNoTooltip,
                    confirmation: AppStrings.ordersCopyOrderNoDone,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                AppStrings.paymentOrderNoHint,
                style: AppTextStyles.statusBody,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        AppSectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      formatThbDecimal(payment.totalAmount),
                      style: AppTextStyles.authCardHeading.copyWith(
                        color: AppColors.accent,
                      ),
                    ),
                  ),
                  CopyIconButton(
                    // The API's own string ("1250.00"), not "฿1,250.00".
                    value: payment.totalAmount,
                    tooltip:
                        '${AppStrings.paymentCopyPrefix}'
                        '${AppStrings.paymentFieldAmount}',
                    confirmation:
                        '${AppStrings.paymentCopyPrefix}'
                        '${AppStrings.paymentFieldAmount}'
                        '${AppStrings.paymentCopiedSuffix}',
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                AppStrings.paymentAmountHint,
                style: AppTextStyles.statusBody,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        AppSectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PaymentCopyRow(
                label: AppStrings.paymentFieldBank,
                display: bank.bankName,
                copyValue: bank.bankName,
              ),
              const SizedBox(height: AppSpacing.md),
              PaymentCopyRow(
                label: AppStrings.paymentFieldAccountName,
                display: bank.accountName,
                copyValue: bank.accountName,
              ),
              const SizedBox(height: AppSpacing.md),
              PaymentCopyRow(
                label: AppStrings.paymentFieldAccountNo,
                display: formatAccountNumberForDisplay(bank.accountNo),
                copyValue: bank.accountNo,
              ),
              if (promptpay != null) ...[
                const SizedBox(height: AppSpacing.md),
                PaymentCopyRow(
                  label: AppStrings.paymentFieldPromptPay,
                  display: formatPromptPayForDisplay(promptpay),
                  copyValue: promptpay,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _CountdownRow extends StatelessWidget {
  const _CountdownRow({required this.remaining});

  final Duration remaining;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            AppStrings.paymentCountdownLabel,
            style: AppTextStyles.cardSubtitle,
          ),
        ),
        Text(
          formatCountdownMmSs(remaining),
          style: AppTextStyles.authCardHeading,
        ),
      ],
    );
  }
}
