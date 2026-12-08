import 'package:flutter/material.dart';

import '../../core/constants/app_sizes.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme_extension.dart';
import 'app_button.dart';

class AppErrorState extends StatelessWidget {
  final String? message;
  final VoidCallback? onRetry;

  const AppErrorState({super.key, this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSizes.p24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(AppSizes.p24),
              decoration: BoxDecoration(
                color: c.expenseContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.error_outline, size: 64, color: c.expense),
            ),
            const SizedBox(height: AppSizes.p16),
            Text(
              message ?? AppStrings.errorOccurred,
              style: AppTextStyles.titleMedium,
              textAlign: TextAlign.center,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: AppSizes.p24),
              AppButton(
                text: AppStrings.retry,
                onPressed: onRetry,
                backgroundColor: c.expense,
                width: 160,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
