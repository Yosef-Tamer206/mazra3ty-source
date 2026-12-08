import 'package:flutter/material.dart';

import 'app_theme.dart';

abstract class AppTextStyles {
  static TextStyle get headlineLarge => TextStyle(fontFamily: AppTheme.fontFamily, 
        fontSize: 24.0,
        fontWeight: FontWeight.bold,
      );

  static TextStyle get headlineMedium => TextStyle(fontFamily: AppTheme.fontFamily, 
        fontSize: 20.0,
        fontWeight: FontWeight.bold,
      );

  static TextStyle get titleLarge => TextStyle(fontFamily: AppTheme.fontFamily, 
        fontSize: 18.0,
        fontWeight: FontWeight.w700,
      );

  static TextStyle get titleMedium => TextStyle(fontFamily: AppTheme.fontFamily, 
        fontSize: 16.0,
        fontWeight: FontWeight.w600,
      );

  static TextStyle get titleSmall => TextStyle(fontFamily: AppTheme.fontFamily, 
        fontSize: 14.0,
        fontWeight: FontWeight.w600,
      );

  static TextStyle get bodyLarge => TextStyle(fontFamily: AppTheme.fontFamily, 
        fontSize: 16.0,
        fontWeight: FontWeight.normal,
      );

  static TextStyle get bodyMedium => TextStyle(fontFamily: AppTheme.fontFamily, 
        fontSize: 14.0,
        fontWeight: FontWeight.normal,
      );

  static TextStyle get bodySmall => TextStyle(fontFamily: AppTheme.fontFamily, 
        fontSize: 12.0,
        fontWeight: FontWeight.normal,
      );

  static TextStyle get labelLarge => TextStyle(fontFamily: AppTheme.fontFamily, 
        fontSize: 14.0,
        fontWeight: FontWeight.bold,
      );

  static TextStyle get labelSmall => TextStyle(fontFamily: AppTheme.fontFamily, 
        fontSize: 10.0,
        fontWeight: FontWeight.normal,
      );
}
