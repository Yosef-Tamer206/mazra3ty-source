import 'package:flutter/material.dart';

import '../../../core/theme/app_theme_extension.dart';

/// The mic that sits in the green header, next to the notification bell.
///
/// Idle: white outline on the header. Listening: white fill, green mic and a
/// soft halo, so it is obvious the phone is hearing him right now.
class VoiceButton extends StatelessWidget {
  final bool listening;
  final VoidCallback onTap;

  const VoiceButton({
    super.key,
    required this.listening,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Semantics(
      button: true,
      label: listening ? 'بيسمع' : 'أوامر صوت',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: listening ? Colors.white : const Color(0x29FFFFFF),
            borderRadius: BorderRadius.circular(12),
            boxShadow: listening
                ? [
                    BoxShadow(
                      color: Colors.white.withValues(alpha: 0.18),
                      spreadRadius: 6,
                    ),
                  ]
                : null,
          ),
          // The sparkle in the corner is what says "this one is AI": a plain
          // mic reads as dictation, which is the old offline parser.
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                Icons.mic_rounded,
                size: 18,
                color: listening ? c.primary : Colors.white,
              ),
              Positioned(
                top: 4,
                right: 4,
                child: Icon(
                  Icons.auto_awesome,
                  size: 8,
                  color: listening ? c.primary : Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
