import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/design_system/app_dimens.dart';
import '../../../../core/theme/app_colors.dart';

/// Copies [value] to the clipboard and confirms with a SnackBar. The
/// [tooltip] doubles as the accessibility label — an icon-only button needs
/// one.
class CopyIconButton extends StatelessWidget {
  const CopyIconButton({
    super.key,
    required this.value,
    required this.tooltip,
    required this.confirmation,
  });

  final String value;
  final String tooltip;
  final String confirmation;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      icon: const Icon(Icons.copy_rounded, size: AppDimens.iconSm),
      color: AppColors.textSecondary,
      visualDensity: VisualDensity.compact,
      onPressed: () async {
        final messenger = ScaffoldMessenger.of(context);
        await Clipboard.setData(ClipboardData(text: value));
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(confirmation)));
      },
    );
  }
}
