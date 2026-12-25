import 'package:flutter/material.dart';

import '../../../../core/design_system/app_spacing.dart';
import '../../../../core/strings/app_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/copy_icon_button.dart';

/// One labelled value with its own copy button.
///
/// 🔴 [display] is what the buyer reads; [copyValue] is what lands on the
/// clipboard, and callers pass the API's value for it — never [display]
/// (SCR-08 AC-2: a grouped account number pasted into a banking app is a
/// different string from the one the server sent).
class PaymentCopyRow extends StatelessWidget {
  const PaymentCopyRow({
    super.key,
    required this.label,
    required this.display,
    required this.copyValue,
  });

  final String label;
  final String display;
  final String copyValue;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppTextStyles.formLabel),
              const SizedBox(height: AppSpacing.xs),
              Text(display, style: AppTextStyles.inputTextOnDark),
            ],
          ),
        ),
        CopyIconButton(
          value: copyValue,
          tooltip: '${AppStrings.paymentCopyPrefix}$label',
          confirmation:
              '${AppStrings.paymentCopyPrefix}$label'
              '${AppStrings.paymentCopiedSuffix}',
        ),
      ],
    );
  }
}
