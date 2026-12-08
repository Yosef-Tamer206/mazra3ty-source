import 'package:flutter/material.dart';

import '../../core/constants/app_sizes.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme_extension.dart';

enum AppNotificationType { success, error, warning, info }

class AppNotification {
  static OverlayEntry? _currentEntry;

  static void show(
    BuildContext context, {
    required String message,
    AppNotificationType type = AppNotificationType.success,
    Duration duration = const Duration(milliseconds: 2600),
  }) {
    _currentEntry?.remove();
    _currentEntry = null;

    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;

    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) => _TopNotificationWidget(
        message: message,
        type: type,
        onDismiss: () {
          if (_currentEntry == entry) {
            entry.remove();
            _currentEntry = null;
          }
        },
        duration: duration,
      ),
    );

    _currentEntry = entry;
    overlay.insert(entry);
  }

  static void showSuccess(BuildContext context, String message) {
    show(context, message: message, type: AppNotificationType.success);
  }

  static void showError(BuildContext context, String message) {
    show(context, message: message, type: AppNotificationType.error);
  }

  static void showWarning(BuildContext context, String message) {
    show(context, message: message, type: AppNotificationType.warning);
  }

  static void showInfo(BuildContext context, String message) {
    show(context, message: message, type: AppNotificationType.info);
  }
}

class _TopNotificationWidget extends StatefulWidget {
  final String message;
  final AppNotificationType type;
  final VoidCallback onDismiss;
  final Duration duration;

  const _TopNotificationWidget({
    required this.message,
    required this.type,
    required this.onDismiss,
    required this.duration,
  });

  @override
  State<_TopNotificationWidget> createState() => _TopNotificationWidgetState();
}

class _TopNotificationWidgetState extends State<_TopNotificationWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _offsetAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );

    _offsetAnimation = Tween<Offset>(
      begin: const Offset(0, -1.0),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeIn));

    _controller.forward();

    Future.delayed(widget.duration, () {
      if (mounted) {
        _controller.reverse().then((_) {
          if (mounted) widget.onDismiss();
        });
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final c = context.appColors;

    Color bgColor;
    Color borderColor;
    Color iconColor;
    Color textColor;
    IconData icon;

    switch (widget.type) {
      case AppNotificationType.success:
        bgColor = c.notificationSuccessBg;
        borderColor = c.notificationSuccessBorder;
        iconColor = c.notificationSuccessIcon;
        textColor = c.notificationSuccessText;
        icon = Icons.check_circle_rounded;
        break;
      case AppNotificationType.error:
        bgColor = c.notificationErrorBg;
        borderColor = c.notificationErrorBorder;
        iconColor = c.notificationErrorIcon;
        textColor = c.notificationErrorText;
        icon = Icons.error_rounded;
        break;
      case AppNotificationType.warning:
        bgColor = c.notificationWarningBg;
        borderColor = c.notificationWarningBorder;
        iconColor = c.notificationWarningIcon;
        textColor = c.notificationWarningText;
        icon = Icons.warning_rounded;
        break;
      case AppNotificationType.info:
        bgColor = c.notificationInfoBg;
        borderColor = c.notificationInfoBorder;
        iconColor = c.notificationInfoIcon;
        textColor = c.notificationInfoText;
        icon = Icons.info_rounded;
        break;
    }

    return Positioned(
      top: mediaQuery.padding.top + 10,
      left: 16,
      right: 16,
      child: SlideTransition(
        position: _offsetAnimation,
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: Material(
            color: Colors.transparent,
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSizes.p16,
                  vertical: AppSizes.p14,
                ),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(AppSizes.r16),
                  border: Border.all(color: borderColor, width: 1),
                  boxShadow: [
                    BoxShadow(
                      color: c.shadow,
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Icon(icon, color: iconColor, size: 24),
                    const SizedBox(width: AppSizes.p12),
                    Expanded(
                      child: Text(
                        widget.message,
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
