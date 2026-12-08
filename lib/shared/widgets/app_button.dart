import 'package:flutter/material.dart';

import '../../core/constants/app_sizes.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme_extension.dart';

class AppButton extends StatefulWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool isOutlined;
  final IconData? icon;
  final Color? backgroundColor;
  final Color? textColor;
  final Color? borderColor;
  final double? width;
  final double height;

  const AppButton({
    super.key,
    required this.text,
    this.onPressed,
    this.isLoading = false,
    this.isOutlined = false,
    this.icon,
    this.backgroundColor,
    this.textColor,
    this.borderColor,
    this.width,
    this.height = AppSizes.buttonHeight,
  });

  @override
  State<AppButton> createState() => _AppButtonState();
}

class _AppButtonState extends State<AppButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final isEnabled = widget.onPressed != null && !widget.isLoading;

    Widget buttonContent;

    if (widget.isOutlined) {
      final borderCol = widget.borderColor ??
          (isEnabled ? (widget.backgroundColor ?? c.primary) : c.border);
      final textCol =
          isEnabled ? (widget.textColor ?? c.primary) : c.textMuted;

      buttonContent = OutlinedButton(
        onPressed: isEnabled ? widget.onPressed : null,
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: borderCol, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSizes.r12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: AppSizes.p16),
        ),
        child: _buildChild(textCol),
      );
    } else {
      final activeBgColor = widget.backgroundColor ?? c.primary;
      final activeTextColor = widget.textColor ?? c.textOnPrimary;

      buttonContent = ElevatedButton(
        onPressed: isEnabled ? widget.onPressed : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: activeBgColor,
          disabledBackgroundColor: c.buttonDisabledBg,
          foregroundColor: activeTextColor,
          disabledForegroundColor: c.buttonDisabledText,
          elevation: isEnabled ? 2 : 0,
          shadowColor:
              isEnabled ? c.primary.withValues(alpha: 0.3) : Colors.transparent,
          side: widget.borderColor != null
              ? BorderSide(color: widget.borderColor!, width: 1.2)
              : null,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSizes.r12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: AppSizes.p16),
        ),
        child: _buildChild(isEnabled ? activeTextColor : c.buttonDisabledText),
      );
    }

    return AnimatedScale(
      scale: _isPressed && isEnabled ? 0.97 : 1.0,
      duration: AppSizes.durationFast,
      curve: AppSizes.curveFast,
      child: GestureDetector(
        onTapDown: (_) {
          if (isEnabled) setState(() => _isPressed = true);
        },
        onTapUp: (_) {
          if (isEnabled) setState(() => _isPressed = false);
        },
        onTapCancel: () {
          if (isEnabled) setState(() => _isPressed = false);
        },
        child: SizedBox(
          width: widget.width ?? double.infinity,
          height: widget.height,
          child: buttonContent,
        ),
      ),
    );
  }

  Widget _buildChild(Color color) {
    if (widget.isLoading) {
      return SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(
          strokeWidth: 2.2,
          valueColor: AlwaysStoppedAnimation<Color>(color),
        ),
      );
    }

    if (widget.icon != null) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(widget.icon, size: AppSizes.iconMd, color: color),
          const SizedBox(width: AppSizes.p8),
          Flexible(
            child: Text(
              widget.text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.labelLarge.copyWith(
                color: color,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      );
    }

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        widget.text,
        maxLines: 1,
        style: AppTextStyles.labelLarge.copyWith(
          color: color,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
