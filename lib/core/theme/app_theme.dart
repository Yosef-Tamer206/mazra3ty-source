import 'package:flutter/material.dart';

import '../constants/app_sizes.dart';
import 'app_text_styles.dart';
import 'app_theme_extension.dart';

abstract class AppTheme {
  /// The bundled Cairo family declared in pubspec.yaml. Everything renders in
  /// Cairo with no runtime font download.
  static const String fontFamily = 'Cairo';

  static ThemeData get lightTheme => lightWith(AppThemeColors.light);
  static ThemeData get darkTheme => darkWith(AppThemeColors.dark);

  static ThemeData lightWith(AppThemeColors c) {
    final textTheme =
        ThemeData(brightness: Brightness.light).textTheme.apply(fontFamily: fontFamily);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      primaryColor: c.primary,
      scaffoldBackgroundColor: c.scaffoldBackground,
      fontFamily: fontFamily,
      textTheme: textTheme,
      extensions: [c],
      colorScheme: ColorScheme.light(
        primary: c.primary,
        onPrimary: c.textOnPrimary,
        primaryContainer: c.primaryContainer,
        secondary: c.warning,
        onSecondary: c.textOnPrimary,
        secondaryContainer: c.warningContainer,
        surface: c.surface,
        onSurface: c.textPrimary,
        error: c.expense,
        onError: c.textOnPrimary,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: c.primary,
        foregroundColor: c.textOnPrimary,
        elevation: 2,
        shadowColor: const Color(0x20000000),
        centerTitle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            bottom: Radius.circular(AppSizes.r16),
          ),
        ),
        titleTextStyle: AppTextStyles.titleMedium.copyWith(
          color: c.textOnPrimary,
          fontWeight: FontWeight.bold,
        ),
        iconTheme: IconThemeData(color: c.textOnPrimary, size: 22),
      ),
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSizes.r16),
          side: BorderSide(color: c.border, width: 1.0),
        ),
        margin: const EdgeInsets.symmetric(
          horizontal: AppSizes.p16,
          vertical: AppSizes.p8,
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: c.navBackground,
        selectedItemColor: c.primary,
        unselectedItemColor: c.textMuted,
        type: BottomNavigationBarType.fixed,
        elevation: AppSizes.elevationLg,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.inputFill,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSizes.p16,
          vertical: AppSizes.p14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSizes.r12),
          borderSide: BorderSide(color: c.border, width: 1.0),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSizes.r12),
          borderSide: BorderSide(color: c.border, width: 1.0),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSizes.r12),
          borderSide: BorderSide(color: c.primary, width: 2.0),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSizes.r12),
          borderSide: BorderSide(color: c.expense, width: 1.0),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSizes.r12),
          borderSide: BorderSide(color: c.expense, width: 2.0),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: c.primary,
          foregroundColor: c.textOnPrimary,
          minimumSize: const Size.fromHeight(AppSizes.buttonHeight),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSizes.r12),
          ),
          textStyle: AppTextStyles.labelLarge,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSizes.r20),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        elevation: 8,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppSizes.r20),
          ),
        ),
      ),
    );
  }

  static ThemeData darkWith(AppThemeColors c) {
    final textTheme =
        ThemeData(brightness: Brightness.dark).textTheme.apply(fontFamily: fontFamily);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      primaryColor: c.primary,
      scaffoldBackgroundColor: c.scaffoldBackground,
      fontFamily: fontFamily,
      extensions: [c],
      textTheme: textTheme.apply(
        bodyColor: c.textPrimary,
        displayColor: c.textPrimary,
      ),
      colorScheme: ColorScheme.dark(
        primary: c.primary,
        onPrimary: c.textOnPrimary,
        primaryContainer: c.primaryContainer,
        onPrimaryContainer: c.primaryLight,
        secondary: c.warning,
        onSecondary: c.textOnPrimary,
        secondaryContainer: c.warningContainer,
        surface: c.surface,
        onSurface: c.textPrimary,
        error: c.expense,
        onError: c.textOnPrimary,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: const Color(0xFF0E2018),
        foregroundColor: Colors.white,
        elevation: 2,
        shadowColor: const Color(0x50000000),
        centerTitle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            bottom: Radius.circular(AppSizes.r16),
          ),
        ),
        titleTextStyle: AppTextStyles.titleMedium.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.bold,
        ),
        iconTheme: const IconThemeData(color: Colors.white, size: 22),
      ),
      cardTheme: CardThemeData(
        color: c.surfaceElevated,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSizes.r16),
          side: BorderSide(color: c.border, width: 1.0),
        ),
        margin: const EdgeInsets.symmetric(
          horizontal: AppSizes.p16,
          vertical: AppSizes.p8,
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: c.navBackground,
        selectedItemColor: c.primary,
        unselectedItemColor: c.textMuted,
        type: BottomNavigationBarType.fixed,
        elevation: AppSizes.elevationLg,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.inputFill,
        hintStyle: TextStyle(color: c.textMuted),
        labelStyle: TextStyle(color: c.textSecondary),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSizes.p16,
          vertical: AppSizes.p14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSizes.r12),
          borderSide: BorderSide(color: c.border, width: 1.0),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSizes.r12),
          borderSide: BorderSide(color: c.border, width: 1.0),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSizes.r12),
          borderSide: BorderSide(color: c.primary, width: 2.0),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSizes.r12),
          borderSide: BorderSide(color: c.expense, width: 1.0),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSizes.r12),
          borderSide: BorderSide(color: c.expense, width: 2.0),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: c.primary,
          foregroundColor: c.textOnPrimary,
          minimumSize: const Size.fromHeight(AppSizes.buttonHeight),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSizes.r12),
          ),
          textStyle: AppTextStyles.labelLarge,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surfaceElevated,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSizes.r20),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surfaceElevated,
        elevation: 10,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppSizes.r20),
          ),
        ),
      ),
    );
  }
}
