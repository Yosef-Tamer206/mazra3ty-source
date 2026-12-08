import 'package:flutter/material.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme_extension.dart';

class AppDialog extends StatelessWidget {
  final String title;
  final Widget content;
  final List<Widget>? actions;
  final IconData? icon;
  final Color? iconColor;

  const AppDialog({
    super.key,
    required this.title,
    required this.content,
    this.actions,
    this.icon,
    this.iconColor,
  });

  static Future<T?> show<T>({
    required BuildContext context,
    required String title,
    required Widget content,
    List<Widget>? actions,
    IconData? icon,
    Color? iconColor,
  }) {
    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: true,
      barrierLabel: '',
      barrierColor: Colors.black.withValues(alpha: 0.65),
      transitionDuration: AppSizes.durationNormal,
      pageBuilder: (ctx, anim1, anim2) {
        final media = MediaQuery.of(ctx);
        final screen = media.size;
        final keyboard = media.viewInsets.bottom;
        final hInset = screen.width < 380 ? AppSizes.p12 : AppSizes.p20;
        // Shrink the outer margins while the keyboard is up so the dialog keeps
        // as much height as possible; the keyboard offset is applied exactly
        // once, here, so the dialog is never squeezed twice.
        final vInset = keyboard > 0 ? AppSizes.p8 : AppSizes.p24;
        final available = screen.height - keyboard - (vInset * 2);
        final maxHeight = available > 0 ? available : screen.height * 0.9;
        return AnimatedPadding(
          duration: AppSizes.durationFast,
          curve: Curves.easeOut,
          padding: EdgeInsets.fromLTRB(
            hInset,
            vInset,
            hInset,
            keyboard + vInset,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: AppDialog(
                title: title,
                content: content,
                actions: actions,
                icon: icon,
                iconColor: iconColor,
              ),
            ),
          ),
        );
      },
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
    final effectiveIconColor = iconColor ?? c.primary;

    // A plain Material (instead of Dialog) so the keyboard inset is applied by
    // show() exactly once and the card can use every pixel above the keyboard.
    return Material(
      color: c.surfaceElevated,
      elevation: 10,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSizes.r20),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSizes.p20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      if (icon != null) ...[
                        Container(
                          padding: const EdgeInsets.all(AppSizes.p8),
                          decoration: BoxDecoration(
                            color: effectiveIconColor.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            icon,
                            color: effectiveIconColor,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: AppSizes.p10),
                      ],
                      Flexible(
                        child: Text(
                          title,
                          style: AppTextStyles.titleLarge.copyWith(
                            fontWeight: FontWeight.bold,
                            color: c.textPrimary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(
                    Icons.close_rounded,
                    color: c.textMuted,
                    size: 20,
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
            const SizedBox(height: AppSizes.p16),
            Flexible(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: content,
              ),
            ),
            if (actions != null && actions!.isNotEmpty) ...[
              const SizedBox(height: AppSizes.p20),
              Row(children: actions!),
            ],
          ],
        ),
      ),
    );
  }
}
