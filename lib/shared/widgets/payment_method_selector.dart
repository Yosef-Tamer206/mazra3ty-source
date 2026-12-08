import 'package:flutter/material.dart';
import '../../core/constants/app_strings.dart';

import '../../core/constants/app_sizes.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme_extension.dart';

class PaymentMethodSelector extends StatelessWidget {
  final String selectedMethod;
  final ValueChanged<String> onChanged;
  final List<String> methods;

  const PaymentMethodSelector({
    super.key,
    required this.selectedMethod,
    required this.onChanged,
    this.methods = const [],
  });

  IconData _getIconForMethod(String method) {
    if (method == AppStrings.walletAmount) {
      return Icons.account_balance_wallet_rounded;
    }
    if (method == AppStrings.instapayAmount) {
      return Icons.qr_code_rounded;
    }
    if (method == AppStrings.cashAmount) {
      return Icons.payments_rounded;
    }
    return Icons.payment_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final effectiveMethods = methods.isEmpty
        ? [AppStrings.cashAmount, AppStrings.walletAmount, AppStrings.instapayAmount]
        : methods;

    return Column(
      children: effectiveMethods.map((method) {
        final isSelected = method == selectedMethod;
        final icon = _getIconForMethod(method);

        return Padding(
          padding: const EdgeInsets.only(bottom: AppSizes.p8),
          child: GestureDetector(
            onTap: () => onChanged(method),
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: AppSizes.durationFast,
              curve: AppSizes.curveFast,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSizes.p16,
                vertical: AppSizes.p12,
              ),
              decoration: BoxDecoration(
                color: isSelected ? c.primaryContainer : c.surface,
                borderRadius: BorderRadius.circular(AppSizes.r12),
                border: Border.all(
                  color: isSelected ? c.primary : c.border,
                  width: isSelected ? 2.0 : 1.0,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: c.primary.withValues(alpha: 0.12),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSizes.p8),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? c.primary.withValues(alpha: 0.15)
                          : c.scaffoldBackground,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      icon,
                      size: 20,
                      color: isSelected ? c.primary : c.textSecondary,
                    ),
                  ),
                  const SizedBox(width: AppSizes.p12),
                  Expanded(
                    child: Text(
                      method,
                      style: AppTextStyles.titleSmall.copyWith(
                        fontWeight:
                            isSelected ? FontWeight.bold : FontWeight.w600,
                        color: isSelected ? c.primaryDark : c.textPrimary,
                      ),
                    ),
                  ),
                  AnimatedSwitcher(
                    duration: AppSizes.durationFast,
                    child: Icon(
                      isSelected
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      key: ValueKey(isSelected),
                      size: 22,
                      color: isSelected ? c.primary : c.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
