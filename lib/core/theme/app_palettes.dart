import 'package:flutter/material.dart';
import 'app_theme_extension.dart';

class AppPalette {
  final String id;
  final Color swatch;
  final bool dark;
  final AppThemeColors colors;
  const AppPalette(this.id, this.swatch, this.dark, this.colors);
}

abstract class AppPalettes {
  static Color _hsl(Color base, double s, double l) {
    final h = HSLColor.fromColor(base);
    return h.withSaturation(s).withLightness(l).toColor();
  }

  static AppPalette _light(String id, Color primary) {
    final c = AppThemeColors.light;
    final soft = _hsl(primary, 0.45, 0.93);
    final bg = _hsl(primary, 0.18, 0.97);
    return AppPalette(
      id,
      primary,
      false,
      c.copyWith(
        scaffoldBackground: bg,
        inputFillReadOnly: bg,
        primaryContainer: soft,
        primary: primary,
        primaryDark: _hsl(primary, 0.6, 0.22),
        primaryLight: _hsl(primary, 0.5, 0.42),
        textPrimary: _hsl(primary, 0.25, 0.1),
        textSecondary: _hsl(primary, 0.1, 0.35),
        textMuted: _hsl(primary, 0.06, 0.58),
        border: _hsl(primary, 0.14, 0.9),
        divider: _hsl(primary, 0.16, 0.94),
        buttonDisabledBg: _hsl(primary, 0.14, 0.9),
        buttonDisabledText: _hsl(primary, 0.1, 0.35),
        income: primary,
        success: primary,
        successContainer: soft,
        navSelectedPill: soft,
        notificationSuccessBg: soft,
        notificationSuccessBorder: _hsl(primary, 0.4, 0.75),
        notificationSuccessText: _hsl(primary, 0.6, 0.2),
        notificationSuccessIcon: primary,
      ),
    );
  }

  static final List<AppPalette> all = [
    AppPalette('green', const Color(0xFF1E5E3A), false, AppThemeColors.light),
    AppPalette('darkGreen', const Color(0xFF3DAA6A), true, AppThemeColors.dark),
    _light('cream', const Color(0xFFB8812F)),
    _light('red', const Color(0xFFC62828)),
    _light('yellow', const Color(0xFFC28A00)),
    _light('orange', const Color(0xFFE65100)),
    _light('purple', const Color(0xFF6A1B9A)),
    _light('teal', const Color(0xFF00838F)),
    _light('pink', const Color(0xFFD81B60)),
    _light('grey', const Color(0xFF546E7A)),
    _light('navy', const Color(0xFF16275C)),
    AppPalette(
      'darkBlue',
      const Color(0xFF64B5F6),
      true,
      AppThemeColors.dark.copyWith(
        scaffoldBackground: const Color(0xFF0F1620),
        surface: const Color(0xFF1A2331),
        surfaceElevated: const Color(0xFF222E40),
        primaryContainer: const Color(0xFF16293F),
        primary: const Color(0xFF3B8EDB),
        primaryDark: const Color(0xFF64B5F6),
        primaryLight: const Color(0xFF90CAF9),
        textSecondary: const Color(0xFF9DB2C8),
        textMuted: const Color(0xFF7C91A8),
        border: const Color(0xFF273448),
        divider: const Color(0xFF202C3D),
        navBackground: const Color(0xFF1A2331),
        navSelectedPill: const Color(0xFF16293F),
        inputFill: const Color(0xFF1A2331),
        inputFillReadOnly: const Color(0xFF121B28),
        buttonDisabledBg: const Color(0xFF222E40),
        buttonDisabledText: const Color(0xFF7C91A8),
      ),
    ),
  ];

  static AppPalette byId(String? id) =>
      all.firstWhere((p) => p.id == id, orElse: () => all.first);
}
