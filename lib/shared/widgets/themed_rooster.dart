import 'package:flutter/material.dart';

import '../../core/theme/app_theme_extension.dart';

/// The line-art rooster, tinted with the selected theme color.
class ThemedRooster extends StatelessWidget {
  final double width;
  const ThemedRooster({super.key, this.width = 130});

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return ColorFiltered(
      colorFilter: ColorFilter.mode(c.primary, BlendMode.srcIn),
      child: Image.asset('assets/images/rooster_line.png', width: width),
    );
  }
}

/// White splash shown by the app while it checks the session. The rooster and
/// the name follow the selected theme.
class ThemedSplash extends StatelessWidget {
  const ThemedSplash({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ThemedRooster(width: 170),
            const SizedBox(height: 14),
            Text(
              'مزرعتي',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: c.primary,
              ),
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.2, color: c.primary),
            ),
          ],
        ),
      ),
    );
  }
}
