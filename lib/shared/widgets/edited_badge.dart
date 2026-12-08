import 'package:flutter/material.dart';

import '../../core/constants/app_sizes.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme_extension.dart';

class EditedBadge extends StatelessWidget {
  final String label;

  EditedBadge({super.key, String? label}) : label = label ?? AppStrings.editedBadge;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizes.p8,
        vertical: AppSizes.p4,
      ),
      decoration: BoxDecoration(
        color: c.warningContainer,
        borderRadius: BorderRadius.circular(AppSizes.r8),
        border: Border.all(color: c.warning.withValues(alpha: 0.5), width: 1.0),
      ),
      child: Text(
        label,
        style: AppTextStyles.bodySmall.copyWith(
          color: c.warning,
          fontWeight: FontWeight.bold,
          fontSize: 11,
        ),
      ),
    );
  }
}
