import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

/// Soft Pastel Automation Material 3 Theme (Light & Dark).
class AppTheme {
  AppTheme._();

  static final ThemeData darkTheme = _build(Brightness.dark);
  static final ThemeData lightTheme = _build(Brightness.light);

  static ThemeData _build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final canvas = dark ? AppColors.backgroundDark : AppColors.backgroundLight;
    final surface = dark ? AppColors.surfaceDark : AppColors.surfaceLight;
    final panel =
        dark ? AppColors.pastelLavenderDark : AppColors.pastelLavender;
    final neutral =
        dark ? AppColors.pastelNeutralDark : AppColors.pastelNeutral;
    final ink = dark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
    final secondaryText =
        dark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;
    final muted = dark ? AppColors.textMutedDark : AppColors.textMutedLight;
    final outline = dark ? AppColors.borderDark : AppColors.borderLight;
    final primary = dark ? AppColors.lime : AppColors.primary;
    final onPrimary = dark ? AppColors.ink : Colors.white;
    final accent = dark ? AppColors.periwinkle : AppColors.periwinkleDeep;

    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.periwinkleDeep,
      brightness: brightness,
    ).copyWith(
      primary: primary,
      onPrimary: onPrimary,
      primaryContainer: panel,
      onPrimaryContainer: ink,
      secondary: accent,
      onSecondary: dark ? AppColors.ink : Colors.white,
      secondaryContainer:
          dark ? AppColors.pastelBlushDark : AppColors.pastelBlush,
      onSecondaryContainer: ink,
      tertiary: dark ? AppColors.pastelMistDark : AppColors.pastelMist,
      surface: surface,
      surfaceContainerLowest: canvas,
      surfaceContainerLow: surface,
      surfaceContainer: neutral,
      surfaceContainerHigh: panel,
      surfaceContainerHighest: panel,
      onSurface: ink,
      onSurfaceVariant: muted,
      outline: outline,
      outlineVariant: outline,
      error: dark ? const Color(0xFFF38BA0) : AppColors.error,
    );

    final base = ThemeData(
      useMaterial3: true,
      fontFamily: 'Plus Jakarta Sans',
      brightness: brightness,
      colorScheme: scheme,
      splashFactory: NoSplash.splashFactory,
      highlightColor: neutral.withValues(alpha: 0.6),
      hoverColor: neutral.withValues(alpha: 0.45),
    );

    final body = base.textTheme;
    final text = body.copyWith(
      displayLarge: TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 38,
        height: 1.12,
        fontWeight: FontWeight.w400,
        letterSpacing: -1.1,
        color: ink,
      ),
      displayMedium: TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 30,
        height: 1.15,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.8,
        color: ink,
      ),
      headlineSmall: TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 22,
        height: 1.2,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        color: ink,
      ),
      titleLarge: TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 19,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.4,
        color: ink,
      ),
      titleMedium: body.titleMedium?.copyWith(
        fontSize: 15.5,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.25,
        color: ink,
      ),
      titleSmall: body.titleSmall?.copyWith(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.15,
        color: ink,
      ),
      bodyLarge: body.bodyLarge?.copyWith(
        fontSize: 15,
        height: 1.5,
        color: ink,
      ),
      bodyMedium: body.bodyMedium?.copyWith(
        fontSize: 13.5,
        height: 1.48,
        color: ink,
      ),
      bodySmall: body.bodySmall?.copyWith(
        fontSize: 12,
        height: 1.4,
        color: muted,
      ),
      labelLarge: body.labelLarge?.copyWith(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
      ),
      labelMedium: body.labelMedium?.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
      labelSmall: body.labelSmall?.copyWith(
        fontSize: 11,
        fontWeight: FontWeight.w600,
      ),
    );

    final pillShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(999),
    );
    OutlineInputBorder fieldBorder(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide(color: color, width: width),
        );

    return base.copyWith(
      scaffoldBackgroundColor: canvas,
      canvasColor: canvas,
      textTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: ink,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: text.titleLarge,
        toolbarHeight: 64,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: outline.withValues(alpha: 0.6)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: fieldBorder(outline),
        enabledBorder: fieldBorder(outline),
        focusedBorder: fieldBorder(primary, 1.4),
        hintStyle: text.bodyMedium?.copyWith(color: muted),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: pillShape,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          textStyle: text.labelLarge,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          elevation: 0,
          shape: pillShape,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: surface,
          foregroundColor: ink,
          side: BorderSide(color: outline),
          shape: pillShape,
          textStyle: text.labelLarge,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: ink,
          textStyle: text.labelLarge,
          shape: pillShape,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: neutral,
        selectedColor: panel,
        checkmarkColor: ink,
        side: BorderSide.none,
        shape: pillShape,
        labelStyle: text.labelMedium?.copyWith(color: ink),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: neutral,
        surfaceTintColor: Colors.transparent,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? ink : muted,
            size: 22,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => text.labelSmall?.copyWith(
            color: states.contains(WidgetState.selected) ? ink : muted,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
          ),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
        ),
      ),
      dividerColor: outline,
      dividerTheme: DividerThemeData(color: outline, thickness: 1, space: 1),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark ? neutral : AppColors.ink,
        contentTextStyle: text.bodyMedium?.copyWith(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        iconColor: secondaryText,
        textColor: ink,
      ),
    );
  }
}
