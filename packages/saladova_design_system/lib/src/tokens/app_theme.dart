import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_typography.dart';
import 'app_spacing.dart';

class AppTheme {
  AppTheme._();

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      // MANDATORY PURE WHITE BACKGROUND (#FFFFFF)
      scaffoldBackgroundColor: AppColors.pureWhite,
      canvasColor: AppColors.pureWhite,
      cardColor: AppColors.pureWhite,
      fontFamily: AppTypography.fontFamily,
      textTheme: ThemeData.light().textTheme.apply(
        fontFamily: AppTypography.fontFamily,
        bodyColor: AppColors.darkCharcoal,
        displayColor: AppColors.darkCharcoal,
      ),
      
      colorScheme: const ColorScheme.light(
        primary: AppColors.digitalLavender,
        onPrimary: AppColors.pureWhite,
        secondary: AppColors.electricLime,
        onSecondary: AppColors.darkCharcoal,
        tertiary: AppColors.coral,
        onTertiary: AppColors.pureWhite,
        surface: AppColors.pureWhite,
        onSurface: AppColors.darkCharcoal,
        error: AppColors.error,
        onError: AppColors.pureWhite,
      ),

      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.pureWhite,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: AppColors.darkCharcoal),
        titleTextStyle: AppTypography.heading2,
      ),

      cardTheme: CardThemeData(
        color: AppColors.pureWhite,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          side: const BorderSide(color: AppColors.borderSubtle, width: 1.0),
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.coral,
          foregroundColor: AppColors.pureWhite,
          elevation: 0,
          minimumSize: const Size(64, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          textStyle: AppTypography.buttonText,
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.pureWhite,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: const BorderSide(color: AppColors.borderSubtle, width: 1.0),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: const BorderSide(color: AppColors.borderSubtle, width: 1.0),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: const BorderSide(color: AppColors.selectedBorder, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: const BorderSide(color: AppColors.error, width: 1.0),
        ),
        labelStyle: AppTypography.bodyBase,
        hintStyle: AppTypography.bodySmall,
      ),

      checkboxTheme: CheckboxThemeData(
        side: WidgetStateBorderSide.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const BorderSide(color: AppColors.selectedBorder, width: 1.5);
          }
          return const BorderSide(color: AppColors.textMuted, width: 1.5);
        }),
      ),
    );
  }
}
