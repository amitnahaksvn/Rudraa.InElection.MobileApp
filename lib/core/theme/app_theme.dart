import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

class AppTheme {
  static ThemeData light() {
    return ThemeData(
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.bgLight,
      colorScheme: const ColorScheme.light(
        primary: AppColors.accentLight,
        onPrimary: AppColors.onAccentLight,
        surface: AppColors.surfaceLight,
        onSurface: AppColors.inkLight,
        secondary: AppColors.accentStrongLight,
        secondaryContainer: AppColors.accentSoftLight,
        onSecondaryContainer: AppColors.inkLight,
        outline: AppColors.borderLight,
      ),
      useMaterial3: true,
      // Fallback for any Text widget that doesn't go through AppTypography or
      // call GoogleFonts directly, so nothing is left on Material's default
      // Roboto.
      textTheme: GoogleFonts.interTextTheme(ThemeData.light().textTheme),
      appBarTheme: const AppBarTheme(
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
    );
  }

  static ThemeData dark() {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.bgDark,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.accentDark,
        onPrimary: AppColors.onAccentDark,
        surface: AppColors.surfaceDark,
        onSurface: AppColors.inkDark,
        secondary: AppColors.accentDark,
        secondaryContainer: AppColors.accentSoftDark,
        onSecondaryContainer: AppColors.inkDark,
        outline: AppColors.borderDark,
      ),
      useMaterial3: true,
      textTheme: GoogleFonts.interTextTheme(ThemeData.dark().textTheme),
      appBarTheme: const AppBarTheme(
        systemOverlayStyle: SystemUiOverlayStyle.light,
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
    );
  }
}
