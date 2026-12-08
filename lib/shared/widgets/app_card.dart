import 'package:flutter/material.dart';

import '../../core/constants/app_sizes.dart';
import '../../core/theme/app_theme_extension.dart';

class AppCard extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final Color? borderColor;
  final double? borderRadius;
  final double elevation;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSizes.p16),
    this.margin,
    this.onTap,
    this.backgroundColor,
    this.borderColor,
    this.borderRadius,
    this.elevation = AppSizes.elevationSm,
  });

  @override
  State<AppCard> createState() => _AppCardState();
}

class _AppCardState extends State<AppCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final effectiveRadius = widget.borderRadius ?? AppSizes.r16;

    Widget cardContent = AnimatedScale(
      scale: _isPressed ? 0.985 : 1.0,
      duration: AppSizes.durationFast,
      curve: AppSizes.curveFast,
      child: AnimatedContainer(
        duration: AppSizes.durationFast,
        width: double.infinity,
        padding: widget.padding,
        decoration: BoxDecoration(
          color: widget.backgroundColor ?? c.surface,
          borderRadius: BorderRadius.circular(effectiveRadius),
          border: Border.all(
            color: widget.borderColor ?? c.border,
            width: 1.0,
          ),
          boxShadow: widget.elevation > 0
              ? [
                  BoxShadow(
                    color: c.shadow,
                    blurRadius: widget.elevation * 4,
                    offset: Offset(0, widget.elevation * 1.5),
                  ),
                ]
              : null,
        ),
        child: widget.child,
      ),
    );

    if (widget.margin != null) {
      cardContent = Padding(padding: widget.margin!, child: cardContent);
    }

    if (widget.onTap != null) {
      return GestureDetector(
        onTapDown: (_) => setState(() => _isPressed = true),
        onTapUp: (_) => setState(() => _isPressed = false),
        onTapCancel: () => setState(() => _isPressed = false),
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: cardContent,
      );
    }

    return cardContent;
  }
}
