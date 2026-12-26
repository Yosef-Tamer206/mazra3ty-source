import 'package:flutter/material.dart';

import 'package:flutter/services.dart';

import '../../core/constants/app_sizes.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme_extension.dart';
import '../../features/voice/domain/voice_intent.dart';
import '../../features/voice/presentation/voice_header_action.dart';

class AppCustomAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final Widget? titleWidget;
  final String? subtitle;
  final Widget? subtitleWidget;
  final List<Widget>? actions;
  final bool showBackButton;
  final VoidCallback? onBackPressed;
  final bool isRootTab;

  /// Inner screens that take voice commands show the same mic the tabs have.
  final bool showVoice;

  /// The screen's own voice handler, when it fills its fields itself.
  final void Function(VoiceIntent)? onVoiceIntent;

  /// The record the screen already shows, so the mic does not ask for it.
  final VoiceTrader? voiceContextTrader;

  final PreferredSizeWidget? bottom;

  const AppCustomAppBar({
    super.key,
    this.title = '',
    this.titleWidget,
    this.subtitle,
    this.subtitleWidget,
    this.actions,
    this.showBackButton = true,
    this.onBackPressed,
    this.isRootTab = false,
    this.showVoice = false,
    this.onVoiceIntent,
    this.voiceContextTrader,
    this.bottom,
  });

  @override
  Size get preferredSize {
    final bottomHeight = bottom?.preferredSize.height ?? 0.0;
    final extraHeight = (subtitle != null || subtitleWidget != null)
        ? 12.0
        : 8.0;
    return Size.fromHeight(kToolbarHeight + extraHeight + bottomHeight);
  }

  @override
  Widget build(BuildContext context) {
    final canPop = ModalRoute.of(context)?.canPop ?? false;
    final displayBack = showBackButton && !isRootTab && canPop;
    final hasSubtitle =
        subtitleWidget != null || (subtitle != null && subtitle!.isNotEmpty);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final pc = context.appColors;
    final darkTop = Color.lerp(pc.primary, Colors.black, 0.6)!;
    final darkBottom = Color.lerp(pc.primary, Colors.black, 0.75)!;
    final topColor = isDark ? darkBottom : pc.primary;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: topColor,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isDark
                ? [darkTop, darkBottom]
                : [pc.primary, pc.primaryDark],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: const BorderRadius.vertical(
            bottom: Radius.circular(AppSizes.r16),
          ),
          boxShadow: [
            BoxShadow(
              color: isDark
                  ? const Color(0x50000000)
                  : const Color(0x20000000),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: SafeArea(
          bottom: false,
          child: DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white),
          child: IconTheme.merge(
            data: const IconThemeData(color: Colors.white),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  height: kToolbarHeight + (hasSubtitle ? 12.0 : 8.0),
                  padding: const EdgeInsets.symmetric(horizontal: AppSizes.p12),
                  child: Row(
                    children: [
                      if (displayBack)
                        Padding(
                          padding: const EdgeInsets.only(left: AppSizes.p8),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap:
                                  onBackPressed ??
                                  () => Navigator.maybePop(context),
                              borderRadius: BorderRadius.circular(AppSizes.r12),
                              child: Container(
                                width: 38,
                                height: 38,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(
                                    AppSizes.r12,
                                  ),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.2),
                                    width: 1,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.arrow_back_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                        )
                      else
                        const SizedBox(width: 8),

                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: displayBack
                              ? CrossAxisAlignment.start
                              : CrossAxisAlignment.center,
                          children: [
                            titleWidget ??
                                Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: displayBack
                                      ? TextAlign.start
                                      : TextAlign.center,
                                  style: AppTextStyles.titleMedium.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                            if (hasSubtitle) ...[
                              const SizedBox(height: 2),
                              subtitleWidget ??
                                  Text(
                                    subtitle!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: displayBack
                                        ? TextAlign.start
                                        : TextAlign.center,
                                    style: AppTextStyles.bodySmall.copyWith(
                                      color: Colors.white.withValues(
                                        alpha: 0.95,
                                      ),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                            ],
                          ],
                        ),
                      ),

                      if (isRootTab ||
                          showVoice ||
                          (actions != null && actions!.isNotEmpty))
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // The mic lives in the green header on the five
                            // root tabs, beside the bell.
                            if (isRootTab || showVoice)
                              VoiceHeaderAction(
                                onIntent: onVoiceIntent,
                                contextTrader: voiceContextTrader,
                              ),
                            ...?actions?.map((action) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4.0,
                                ),
                                child: DefaultTextStyle.merge(
                                  style: const TextStyle(color: Colors.white),
                                  child: action,
                                ),
                              );
                            }).toList(),
                          ],
                        )
                      else if (displayBack)
                        const SizedBox(width: 46)
                      else
                        const SizedBox(width: 8),
                    ],
                  ),
                ),
                if (bottom != null) bottom!,
              ],
            ),
          ),
        ),
      ),
    ),
    );
  }
}
