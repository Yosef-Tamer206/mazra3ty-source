import 'package:flutter/material.dart';

import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme_extension.dart';
import '../../core/utils/arabic_money_formatter.dart';
import '../../core/utils/formatters.dart';

class AppMoneyText extends StatelessWidget {
  final double amount;
  final TextStyle? numericStyle;
  final TextStyle? wordsStyle;
  final Color? color;
  final CrossAxisAlignment crossAxisAlignment;
  final String? prefix;
  final bool showWords;
  final bool unitPrice;

  const AppMoneyText({
    super.key,
    required this.amount,
    this.numericStyle,
    this.wordsStyle,
    this.color,
    this.crossAxisAlignment = CrossAxisAlignment.end,
    this.prefix,
    this.showWords = true,
    this.unitPrice = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final numericStr =
        '${prefix ?? ''}${unitPrice ? AppFormatters.formatUnitPrice(amount) : AppFormatters.formatCurrency(amount)}';
    final wordsStr =
        unitPrice ? '' : ArabicMoneyFormatter.toArabicWords(amount);

    return Column(
      crossAxisAlignment: crossAxisAlignment,
      mainAxisSize: MainAxisSize.min,
      children: [
        // The amount stays on one line and shrinks to fit a narrow card
        // instead of wrapping or overflowing.
        Align(
          alignment: crossAxisAlignment == CrossAxisAlignment.end
              ? AlignmentDirectional.centerEnd
              : (crossAxisAlignment == CrossAxisAlignment.center
                    ? AlignmentDirectional.center
                    : AlignmentDirectional.centerStart),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              numericStr,
              maxLines: 1,
              softWrap: false,
              style: numericStyle ??
                  AppTextStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.bold,
                    color: color ?? c.primary,
                  ),
            ),
          ),
        ),
        if (showWords && wordsStr.isNotEmpty) ...[
          const SizedBox(height: 2.0),
          Text(
            wordsStr,
            maxLines: 2,
            softWrap: true,
            overflow: TextOverflow.ellipsis,
            textAlign: crossAxisAlignment == CrossAxisAlignment.end
                ? TextAlign.right
                : (crossAxisAlignment == CrossAxisAlignment.center
                      ? TextAlign.center
                      : TextAlign.left),
            style: wordsStyle ??
                AppTextStyles.bodySmall.copyWith(
                  color: c.textMuted,
                  fontSize: 11.0,
                ),
          ),
        ],
      ],
    );
  }
}
