import 'package:flutter/material.dart';

import '../../core/constants/app_sizes.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme_extension.dart';
import 'app_button.dart';

class ConfirmationDialog extends StatelessWidget {
  final String title;
  final String message;
  final String confirmText;
  final String cancelText;
  final VoidCallback onConfirm;
  final VoidCallback? onCancel;
  final bool isDanger;

  ConfirmationDialog({
    super.key,
    required this.title,
    required this.message,
    String? confirmText,
    String? cancelText,
    required this.onConfirm,
    this.onCancel,
    this.isDanger = true,
  })  : confirmText = confirmText ?? AppStrings.confirm,
        cancelText = cancelText ?? AppStrings.cancel;

  static Future<bool?> show({
    required BuildContext context,
    required String title,
    required String message,
    String? confirmText,
    String? cancelText,
    bool isDanger = true,
  }) {
    return showGeneralDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierLabel: '',
      barrierColor: Colors.black54,
      transitionDuration: AppSizes.durationNormal,
      pageBuilder: (ctx, anim1, anim2) => ConfirmationDialog(
        title: title,
        message: message,
        confirmText: confirmText,
        cancelText: cancelText,
        isDanger: isDanger,
        onConfirm: () => Navigator.of(ctx).pop(true),
        onCancel: () => Navigator.of(ctx).pop(false),
      ),
      transitionBuilder: (ctx, anim1, anim2, child) {
        final curveAnim = CurvedAnimation(
          parent: anim1,
          curve: AppSizes.curveFast,
        );
        return ScaleTransition(
          scale: Tween<double>(begin: 0.9, end: 1.0).animate(curveAnim),
          child: FadeTransition(opacity: anim1, child: child),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final actionColor = isDanger ? c.expense : c.primary;
    final containerColor = isDanger ? c.expenseContainer : c.primaryContainer;

    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSizes.r20),
      ),
      elevation: 10,
      backgroundColor: c.surfaceElevated,
      child: Padding(
        padding: const EdgeInsets.all(AppSizes.p24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(AppSizes.p16),
              decoration: BoxDecoration(
                color: containerColor,
                shape: BoxShape.circle,
              ),
              child: Icon(
                isDanger
                    ? Icons.delete_outline_rounded
                    : Icons.help_outline_rounded,
                size: AppSizes.iconLg,
                color: actionColor,
              ),
            ),
            const SizedBox(height: AppSizes.p20),
            Text(
              title,
              style: AppTextStyles.titleLarge.copyWith(
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSizes.p10),
            Text(
              message,
              style: AppTextStyles.bodyMedium.copyWith(
                color: c.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSizes.p24),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    text: cancelText,
                    isOutlined: true,
                    onPressed:
                        onCancel ?? () => Navigator.of(context).pop(false),
                  ),
                ),
                const SizedBox(width: AppSizes.p12),
                Expanded(
                  child: AppButton(
                    text: confirmText,
                    backgroundColor: actionColor,
                    onPressed: onConfirm,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
