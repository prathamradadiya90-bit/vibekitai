import 'package:flutter/material.dart';

/// Warm paper surfaces, midnight ink and cobalt action colors.
class AppColors {
  AppColors._();

  // Signature Anchor Colors
  static const ink = Color(0xFF172448); // Charcoal-black circular menu & active pills
  static const paper = Color(0xFFFAF8F0); // Crisp off-white dot-grid canvas
  static const charcoal = Color(0xFF11182B);

  // Signature Pastel Card Surfaces (Light Mode)
  static const pastelLavender = Color(0xFFE1EBFF);
  static const pastelBlush = Color(0xFFFFF0C2);
  static const pastelMist = Color(0xFFDDF1EB);
  static const pastelMint = Color(0xFFECF7F2);
  static const pastelNeutral = Color(0xFFF2EFE5);

  // Signature Data / Meter Accents
  static const periwinkle = Color(0xFFA7BCFF); // Primary meter & operations accent
  static const periwinkleDeep = Color(0xFF314EB7);
  static const blushPink = Color(0xFFFFCCE0); // Top stacked bar & badge accent
  static const blushDeep = Color(0xFFD96996);
  static const mistBlue = Color(0xFFBCCCD8); // Secondary meter & bottom bar accent
  static const mistDeep = Color(0xFF607C91);
  static const dotLight = Color(0xFFE4E0D5);
  static const dotDark = Color(0xFF22242D);

  // Dark Mode Pastel-Tinted Surfaces
  static const pastelLavenderDark = Color(0xFF222E4F);
  static const pastelBlushDark = Color(0xFF3B3324);
  static const pastelMistDark = Color(0xFF193534);
  static const pastelNeutralDark = Color(0xFF222C45);

  // Backward-compatible aliases used throughout the codebase
  static const lime = Color(0xFFFFD85C);
  static const lilac = pastelLavender;
  static const peach = pastelBlush;
  static const mint = pastelMist;

  // Dark Mode Surfaces
  static const backgroundDark = Color(0xFF11182B);
  static const surfaceDark = Color(0xFF18213A);
  static const surfaceCardDark = Color(0xFF222C45);
  static const surfaceElevatedDark = Color(0xFF303C56);

  // Light Mode Surfaces
  static const backgroundLight = Color(0xFFFAF8F0);
  static const surfaceLight = Color(0xFFFFFFFF);
  static const surfaceCardLight = Color(0xFFF2EFE5);
  static const surfaceElevatedLight = Color(0xFFE9E5D9);

  // Primary & Accent Roles
  static const primary = Color(0xFF294CC4);
  static const primaryLight = Color(0xFF2C2E35);
  static const primaryDark = Color(0xFF090A0C);
  static const secondary = Color(0xFF6B7280);
  static const accent = periwinkleDeep;
  static const accentDark = periwinkle;
  static const accentSoftLight = pastelLavender;
  static const accentSoftDark = pastelLavenderDark;
  static const accentWarm = blushDeep;
  static const accentPink = blushDeep;

  // Subtle Gradients
  static const primaryGradient = LinearGradient(
    colors: [Color(0xFF1E2026), ink],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const cardGlowGradient = LinearGradient(
    colors: [Color(0xFF222530), Color(0xFF172448)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const accentGradient = LinearGradient(
    colors: [periwinkle, periwinkleDeep],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const warmCreamGradient = LinearGradient(
    colors: [pastelLavender, pastelMist],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Semantic Feedback Colors
  static const success = Color(0xFF237A57);
  static const warning = Color(0xFFB4691E);
  static const error = Color(0xFFC23B4B);
  static const info = periwinkleDeep;
  static const sageGreen = Color(0xFF3E7C67);
  static const emberOrange = Color(0xFFD96996);
  static const amberGold = Color(0xFFD69A3A);

  // Typography Colors
  static const textPrimaryDark = Color(0xFFF5F6FA);
  static const textSecondaryDark = Color(0xFFB1B5C2);
  static const textMutedDark = Color(0xFFA2AEC5);

  static const textPrimaryLight = Color(0xFF172448);
  static const textSecondaryLight = Color(0xFF646773);
  static const textMutedLight = Color(0xFF666A75);

  // Soft Borders & Dashed Empty Meter Outlines
  static const borderDark = Color(0xFF394561);
  static const borderLight = Color(0xFFDCD9CD);
  static const dashedLight = Color(0xFFC8CBD6);
  static const dashedDark = Color(0xFF3B3F4E);
}

extension AppThemeContextExtension on BuildContext {
  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;

  Color get scaffoldBg =>
      isDarkMode ? AppColors.backgroundDark : AppColors.backgroundLight;
  Color get surfaceBg =>
      isDarkMode ? AppColors.surfaceDark : AppColors.surfaceLight;
  Color get surfaceCard =>
      isDarkMode ? AppColors.surfaceCardDark : AppColors.surfaceCardLight;
  Color get surfaceElevated => isDarkMode
      ? AppColors.surfaceElevatedDark
      : AppColors.surfaceElevatedLight;

  // Soft Dribbble Pastel Card Helpers
  Color get lavenderCard =>
      isDarkMode ? AppColors.pastelLavenderDark : AppColors.pastelLavender;
  Color get blushCard =>
      isDarkMode ? AppColors.pastelBlushDark : AppColors.pastelBlush;
  Color get mistCard =>
      isDarkMode ? AppColors.pastelMistDark : AppColors.pastelMist;
  Color get neutralPill =>
      isDarkMode ? AppColors.pastelNeutralDark : AppColors.pastelNeutral;
  Color get dotColor => isDarkMode ? AppColors.dotDark : AppColors.dotLight;
  Color get dashedOutline =>
      isDarkMode ? AppColors.dashedDark : AppColors.dashedLight;

  Color get borderCol =>
      isDarkMode ? AppColors.borderDark : AppColors.borderLight;
  Color get textPrimary =>
      isDarkMode ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
  Color get textSecondary =>
      isDarkMode ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;
  Color get textMuted =>
      isDarkMode ? AppColors.textMutedDark : AppColors.textMutedLight;
  Color get editorialAccent =>
      isDarkMode ? AppColors.periwinkle : AppColors.periwinkleDeep;
  Color get editorialAccentSoft => lavenderCard;
  Color get activeInk =>
      isDarkMode ? AppColors.lime : AppColors.primary;
  Color get activeOnInk => isDarkMode ? AppColors.ink : Colors.white;
}
