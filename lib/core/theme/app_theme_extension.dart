import 'package:flutter/material.dart';

class AppThemeColors extends ThemeExtension<AppThemeColors> {
  final Color scaffoldBackground;
  final Color surface;
  final Color surfaceElevated;
  final Color primaryContainer;
  final Color primary;
  final Color primaryDark;
  final Color primaryLight;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color textOnPrimary;
  final Color border;
  final Color divider;
  final Color shadow;
  final Color income;
  final Color expense;
  final Color expenseContainer;
  final Color warning;
  final Color warningContainer;
  final Color info;
  final Color infoContainer;
  final Color success;
  final Color successContainer;
  final Color navBackground;
  final Color navSelectedPill;
  final Color notificationSuccessBg;
  final Color notificationSuccessBorder;
  final Color notificationSuccessText;
  final Color notificationSuccessIcon;
  final Color notificationErrorBg;
  final Color notificationErrorBorder;
  final Color notificationErrorText;
  final Color notificationErrorIcon;
  final Color notificationWarningBg;
  final Color notificationWarningBorder;
  final Color notificationWarningText;
  final Color notificationWarningIcon;
  final Color notificationInfoBg;
  final Color notificationInfoBorder;
  final Color notificationInfoText;
  final Color notificationInfoIcon;
  final Color inputFill;
  final Color inputFillReadOnly;
  final Color buttonDisabledBg;
  final Color buttonDisabledText;

  const AppThemeColors({
    required this.scaffoldBackground,
    required this.surface,
    required this.surfaceElevated,
    required this.primaryContainer,
    required this.primary,
    required this.primaryDark,
    required this.primaryLight,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.textOnPrimary,
    required this.border,
    required this.divider,
    required this.shadow,
    required this.income,
    required this.expense,
    required this.expenseContainer,
    required this.warning,
    required this.warningContainer,
    required this.info,
    required this.infoContainer,
    required this.success,
    required this.successContainer,
    required this.navBackground,
    required this.navSelectedPill,
    required this.notificationSuccessBg,
    required this.notificationSuccessBorder,
    required this.notificationSuccessText,
    required this.notificationSuccessIcon,
    required this.notificationErrorBg,
    required this.notificationErrorBorder,
    required this.notificationErrorText,
    required this.notificationErrorIcon,
    required this.notificationWarningBg,
    required this.notificationWarningBorder,
    required this.notificationWarningText,
    required this.notificationWarningIcon,
    required this.notificationInfoBg,
    required this.notificationInfoBorder,
    required this.notificationInfoText,
    required this.notificationInfoIcon,
    required this.inputFill,
    required this.inputFillReadOnly,
    required this.buttonDisabledBg,
    required this.buttonDisabledText,
  });

  static const light = AppThemeColors(
    scaffoldBackground: Color(0xFFF6F8F6),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFE8F4EC),
    primary: Color(0xFF1E5E3A),
    primaryDark: Color(0xFF144328),
    primaryLight: Color(0xFF2E7D4E),
    textPrimary: Color(0xFF19241E),
    textSecondary: Color(0xFF52635A),
    textMuted: Color(0xFF8A9A90),
    textOnPrimary: Color(0xFFFFFFFF),
    border: Color(0xFFE2E8E4),
    divider: Color(0xFFEDF2EE),
    shadow: Color(0x0F000000),
    income: Color(0xFF1E5E3A),
    expense: Color(0xFFDC2626),
    expenseContainer: Color(0xFFFEE2E2),
    warning: Color(0xFFD97706),
    warningContainer: Color(0xFFFEF3C7),
    info: Color(0xFF2563EB),
    infoContainer: Color(0xFFDBEAFE),
    success: Color(0xFF1E5E3A),
    successContainer: Color(0xFFE8F4EC),
    navBackground: Color(0xFFFFFFFF),
    navSelectedPill: Color(0xFFE8F4EC),
    notificationSuccessBg: Color(0xFFE8F4EC),
    notificationSuccessBorder: Color(0xFFA3D9B1),
    notificationSuccessText: Color(0xFF144328),
    notificationSuccessIcon: Color(0xFF1E5E3A),
    notificationErrorBg: Color(0xFFFEE2E2),
    notificationErrorBorder: Color(0xFFFCA5A5),
    notificationErrorText: Color(0xFF991B1B),
    notificationErrorIcon: Color(0xFFDC2626),
    notificationWarningBg: Color(0xFFFEF3C7),
    notificationWarningBorder: Color(0xFFFCD34D),
    notificationWarningText: Color(0xFF92400E),
    notificationWarningIcon: Color(0xFFD97706),
    notificationInfoBg: Color(0xFFDBEAFE),
    notificationInfoBorder: Color(0xFF93C5FD),
    notificationInfoText: Color(0xFF1E40AF),
    notificationInfoIcon: Color(0xFF2563EB),
    inputFill: Color(0xFFFFFFFF),
    inputFillReadOnly: Color(0xFFF6F8F6),
    buttonDisabledBg: Color(0xFFE2E8E4),
    buttonDisabledText: Color(0xFF52635A),
  );

  static const dark = AppThemeColors(
    scaffoldBackground: Color(0xFF0E1712),
    surface: Color(0xFF16231C),
    surfaceElevated: Color(0xFF1D2C23),
    primaryContainer: Color(0xFF183325),
    primary: Color(0xFF3DAA6A),
    primaryDark: Color(0xFF52C480),
    primaryLight: Color(0xFF6BD996),
    textPrimary: Color(0xFFF4F6F4),
    textSecondary: Color(0xFF9CB8A6),
    textMuted: Color(0xFF7E9987),
    textOnPrimary: Color(0xFFFFFFFF),
    border: Color(0xFF253B2E),
    divider: Color(0xFF1E3025),
    shadow: Color(0x40000000),
    income: Color(0xFF4DBF79),
    expense: Color(0xFFEF5350),
    expenseContainer: Color(0xFF331B1B),
    warning: Color(0xFFFBBF24),
    warningContainer: Color(0xFF332712),
    info: Color(0xFF60A5FA),
    infoContainer: Color(0xFF122438),
    success: Color(0xFF4DBF79),
    successContainer: Color(0xFF163322),
    navBackground: Color(0xFF16231C),
    navSelectedPill: Color(0xFF183325),
    notificationSuccessBg: Color(0xFF163322),
    notificationSuccessBorder: Color(0xFF2E8B57),
    notificationSuccessText: Color(0xFF7DD4A0),
    notificationSuccessIcon: Color(0xFF4DBF79),
    notificationErrorBg: Color(0xFF331B1B),
    notificationErrorBorder: Color(0xFF8B2020),
    notificationErrorText: Color(0xFFFF8A80),
    notificationErrorIcon: Color(0xFFEF5350),
    notificationWarningBg: Color(0xFF332712),
    notificationWarningBorder: Color(0xFF856404),
    notificationWarningText: Color(0xFFFBBF24),
    notificationWarningIcon: Color(0xFFF59E0B),
    notificationInfoBg: Color(0xFF122438),
    notificationInfoBorder: Color(0xFF1D4470),
    notificationInfoText: Color(0xFF93C5FD),
    notificationInfoIcon: Color(0xFF60A5FA),
    inputFill: Color(0xFF16231C),
    inputFillReadOnly: Color(0xFF111C16),
    buttonDisabledBg: Color(0xFF1D2C23),
    buttonDisabledText: Color(0xFF7E9987),
  );

  @override
  AppThemeColors copyWith({
    Color? scaffoldBackground,
    Color? surface,
    Color? surfaceElevated,
    Color? primaryContainer,
    Color? primary,
    Color? primaryDark,
    Color? primaryLight,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? textOnPrimary,
    Color? border,
    Color? divider,
    Color? shadow,
    Color? income,
    Color? expense,
    Color? expenseContainer,
    Color? warning,
    Color? warningContainer,
    Color? info,
    Color? infoContainer,
    Color? success,
    Color? successContainer,
    Color? navBackground,
    Color? navSelectedPill,
    Color? notificationSuccessBg,
    Color? notificationSuccessBorder,
    Color? notificationSuccessText,
    Color? notificationSuccessIcon,
    Color? notificationErrorBg,
    Color? notificationErrorBorder,
    Color? notificationErrorText,
    Color? notificationErrorIcon,
    Color? notificationWarningBg,
    Color? notificationWarningBorder,
    Color? notificationWarningText,
    Color? notificationWarningIcon,
    Color? notificationInfoBg,
    Color? notificationInfoBorder,
    Color? notificationInfoText,
    Color? notificationInfoIcon,
    Color? inputFill,
    Color? inputFillReadOnly,
    Color? buttonDisabledBg,
    Color? buttonDisabledText,
  }) {
    return AppThemeColors(
      scaffoldBackground: scaffoldBackground ?? this.scaffoldBackground,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      primaryContainer: primaryContainer ?? this.primaryContainer,
      primary: primary ?? this.primary,
      primaryDark: primaryDark ?? this.primaryDark,
      primaryLight: primaryLight ?? this.primaryLight,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      textOnPrimary: textOnPrimary ?? this.textOnPrimary,
      border: border ?? this.border,
      divider: divider ?? this.divider,
      shadow: shadow ?? this.shadow,
      income: income ?? this.income,
      expense: expense ?? this.expense,
      expenseContainer: expenseContainer ?? this.expenseContainer,
      warning: warning ?? this.warning,
      warningContainer: warningContainer ?? this.warningContainer,
      info: info ?? this.info,
      infoContainer: infoContainer ?? this.infoContainer,
      success: success ?? this.success,
      successContainer: successContainer ?? this.successContainer,
      navBackground: navBackground ?? this.navBackground,
      navSelectedPill: navSelectedPill ?? this.navSelectedPill,
      notificationSuccessBg:
          notificationSuccessBg ?? this.notificationSuccessBg,
      notificationSuccessBorder:
          notificationSuccessBorder ?? this.notificationSuccessBorder,
      notificationSuccessText:
          notificationSuccessText ?? this.notificationSuccessText,
      notificationSuccessIcon:
          notificationSuccessIcon ?? this.notificationSuccessIcon,
      notificationErrorBg: notificationErrorBg ?? this.notificationErrorBg,
      notificationErrorBorder:
          notificationErrorBorder ?? this.notificationErrorBorder,
      notificationErrorText:
          notificationErrorText ?? this.notificationErrorText,
      notificationErrorIcon:
          notificationErrorIcon ?? this.notificationErrorIcon,
      notificationWarningBg:
          notificationWarningBg ?? this.notificationWarningBg,
      notificationWarningBorder:
          notificationWarningBorder ?? this.notificationWarningBorder,
      notificationWarningText:
          notificationWarningText ?? this.notificationWarningText,
      notificationWarningIcon:
          notificationWarningIcon ?? this.notificationWarningIcon,
      notificationInfoBg: notificationInfoBg ?? this.notificationInfoBg,
      notificationInfoBorder:
          notificationInfoBorder ?? this.notificationInfoBorder,
      notificationInfoText: notificationInfoText ?? this.notificationInfoText,
      notificationInfoIcon: notificationInfoIcon ?? this.notificationInfoIcon,
      inputFill: inputFill ?? this.inputFill,
      inputFillReadOnly: inputFillReadOnly ?? this.inputFillReadOnly,
      buttonDisabledBg: buttonDisabledBg ?? this.buttonDisabledBg,
      buttonDisabledText: buttonDisabledText ?? this.buttonDisabledText,
    );
  }

  @override
  AppThemeColors lerp(AppThemeColors? other, double t) {
    if (other == null) return this;
    return AppThemeColors(
      scaffoldBackground:
          Color.lerp(scaffoldBackground, other.scaffoldBackground, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      primaryContainer:
          Color.lerp(primaryContainer, other.primaryContainer, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primaryDark: Color.lerp(primaryDark, other.primaryDark, t)!,
      primaryLight: Color.lerp(primaryLight, other.primaryLight, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      textOnPrimary: Color.lerp(textOnPrimary, other.textOnPrimary, t)!,
      border: Color.lerp(border, other.border, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      shadow: Color.lerp(shadow, other.shadow, t)!,
      income: Color.lerp(income, other.income, t)!,
      expense: Color.lerp(expense, other.expense, t)!,
      expenseContainer:
          Color.lerp(expenseContainer, other.expenseContainer, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningContainer:
          Color.lerp(warningContainer, other.warningContainer, t)!,
      info: Color.lerp(info, other.info, t)!,
      infoContainer: Color.lerp(infoContainer, other.infoContainer, t)!,
      success: Color.lerp(success, other.success, t)!,
      successContainer:
          Color.lerp(successContainer, other.successContainer, t)!,
      navBackground: Color.lerp(navBackground, other.navBackground, t)!,
      navSelectedPill: Color.lerp(navSelectedPill, other.navSelectedPill, t)!,
      notificationSuccessBg:
          Color.lerp(notificationSuccessBg, other.notificationSuccessBg, t)!,
      notificationSuccessBorder: Color.lerp(
          notificationSuccessBorder, other.notificationSuccessBorder, t)!,
      notificationSuccessText:
          Color.lerp(notificationSuccessText, other.notificationSuccessText, t)!,
      notificationSuccessIcon:
          Color.lerp(notificationSuccessIcon, other.notificationSuccessIcon, t)!,
      notificationErrorBg:
          Color.lerp(notificationErrorBg, other.notificationErrorBg, t)!,
      notificationErrorBorder:
          Color.lerp(notificationErrorBorder, other.notificationErrorBorder, t)!,
      notificationErrorText:
          Color.lerp(notificationErrorText, other.notificationErrorText, t)!,
      notificationErrorIcon:
          Color.lerp(notificationErrorIcon, other.notificationErrorIcon, t)!,
      notificationWarningBg:
          Color.lerp(notificationWarningBg, other.notificationWarningBg, t)!,
      notificationWarningBorder: Color.lerp(
          notificationWarningBorder, other.notificationWarningBorder, t)!,
      notificationWarningText:
          Color.lerp(notificationWarningText, other.notificationWarningText, t)!,
      notificationWarningIcon:
          Color.lerp(notificationWarningIcon, other.notificationWarningIcon, t)!,
      notificationInfoBg:
          Color.lerp(notificationInfoBg, other.notificationInfoBg, t)!,
      notificationInfoBorder:
          Color.lerp(notificationInfoBorder, other.notificationInfoBorder, t)!,
      notificationInfoText:
          Color.lerp(notificationInfoText, other.notificationInfoText, t)!,
      notificationInfoIcon:
          Color.lerp(notificationInfoIcon, other.notificationInfoIcon, t)!,
      inputFill: Color.lerp(inputFill, other.inputFill, t)!,
      inputFillReadOnly:
          Color.lerp(inputFillReadOnly, other.inputFillReadOnly, t)!,
      buttonDisabledBg:
          Color.lerp(buttonDisabledBg, other.buttonDisabledBg, t)!,
      buttonDisabledText:
          Color.lerp(buttonDisabledText, other.buttonDisabledText, t)!,
    );
  }
}

extension AppThemeColorsContext on BuildContext {
  AppThemeColors get appColors =>
      Theme.of(this).extension<AppThemeColors>() ?? AppThemeColors.light;
}
