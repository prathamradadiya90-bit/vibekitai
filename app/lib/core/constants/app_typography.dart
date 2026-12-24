import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Clean geometric Plus Jakarta Sans typography system matching the soft pastel
/// automation reference aesthetic (mixed regular + bold editorial headlines,
/// oversized tabular stat numbers, crisp pill labels).
class AppTypography {
  AppTypography._();

  static const String headingFontFamily = 'Plus Jakarta Sans';
  static const String editorialFontFamily = 'Plus Jakarta Sans';
  static const String bodyFontFamily = 'Plus Jakarta Sans';

  static const List<FontFeature> tabularFigures = [
    FontFeature.tabularFigures()
  ];

  /// Display headline style (used by mixed-weight hero headlines).
  static TextStyle editorialDisplay({
    double fontSize = 32,
    FontWeight fontWeight = FontWeight.w400,
    FontStyle fontStyle = FontStyle.normal,
    Color color = AppColors.textPrimaryLight,
  }) =>
      TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: fontSize,
        fontWeight: fontWeight,
        fontStyle: fontStyle,
        height: 1.15,
        letterSpacing: -0.9,
        color: color,
      );

  /// Oversized metric counter (e.g. `780` `/ 1 000`).
  static TextStyle metricBig({
    double fontSize = 42,
    Color color = AppColors.textPrimaryLight,
  }) =>
      TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: fontSize,
        fontWeight: FontWeight.w500,
        height: 1.0,
        letterSpacing: -1.6,
        color: color,
        fontFeatures: tabularFigures,
      );

  static TextStyle h1({Color color = AppColors.textPrimaryLight}) =>
      TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 30,
        fontWeight: FontWeight.w700,
        height: 1.15,
        letterSpacing: -0.8,
        color: color,
      );

  static TextStyle h2({Color color = AppColors.textPrimaryLight}) =>
      TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 22,
        fontWeight: FontWeight.w700,
        height: 1.2,
        letterSpacing: -0.5,
        color: color,
      );

  static TextStyle h3({Color color = AppColors.textPrimaryLight}) =>
      TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 17,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: color,
      );

  static TextStyle bodyLarge({Color color = AppColors.textPrimaryLight}) =>
      TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.5,
        color: color,
      );

  static TextStyle bodyMedium({Color color = AppColors.textPrimaryLight}) =>
      TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
        height: 1.48,
        color: color,
      );

  static TextStyle bodySmall({Color color = AppColors.textSecondaryLight}) =>
      TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: color,
      );

  static TextStyle button({Color color = Colors.white}) =>
      TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.15,
        color: color,
      );

  static TextStyle caption({Color color = AppColors.textSecondaryLight}) =>
      TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.0,
        color: color,
      );
}
