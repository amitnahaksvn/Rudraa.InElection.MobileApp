import 'package:flutter/material.dart';

class AppColors {
  // ── Light theme ──────────────────────────────────────────────────────────
  // The palette is drawn from the brand artwork: the deep teal-navy of the
  // app's background (assets/branding/app_background.jpg), the cyan of the
  // globe logo, and the saffron of the Parliament sunset for highlights.

  static const Color bgLight = Color(0xFFF3F7F9);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color surface2Light = Color(0xFFE8F0F4);
  static const Color borderLight = Color(0xFFDAE5EB);
  static const Color inkLight = Color(0xFF0B2233);
  static const Color inkSoftLight = Color(0xFF4E6575);
  static const Color inkFaintLight = Color(0xFF5A6C7C);
  static const Color accentLight = Color(0xFF07759A);
  static const Color accentStrongLight = Color(0xFF055E7C);
  static const Color accentSoftLight = Color(0xFFDDF0F6);
  static const Color onAccentLight = Color(0xFFFFFFFF);
  static const Color highlightLight = Color(0xFF9A5C00);

  // ── Dark theme ────────────────────────────────────────────────────────────
  /// The navy the background artwork is painted in, so anything that fades
  /// into the page fades into the artwork.
  static const Color bgDark = Color(0xFF002336);
  static const Color surfaceDark = Color(0xFF07314A);
  static const Color surface2Dark = Color(0xFF0D3C57);
  static const Color borderDark = Color(0xFF1C4C68);
  static const Color inkDark = Color(0xFFEAF4F8);
  static const Color inkSoftDark = Color(0xFFA3BCCA);
  static const Color inkFaintDark = Color(0xFF8FA9B8);
  static const Color accentDark = Color(0xFF3CCBDD);
  static const Color accentSoftDark = Color(0xFF0B4560);
  static const Color onAccentDark = Color(0xFF002331);
  static const Color highlightDark = Color(0xFFF5B544);

  // ── Status ────────────────────────────────────────────────────────────────
  // Darkened in light mode so text and icons meet WCAG AA (>= 4.5:1) on white.
  static const Color verifiedLight = Color(0xFF157A4B);
  static const Color disputedLight = Color(0xFFB45309);
  static const Color falseColorLight = Color(0xFFD64545);
  static const Color infoLight = Color(0xFF2D7FF9);
  static const Color aiLight = Color(0xFF7C5CFC);

  static const Color verifiedDark = Color(0xFF3FBF82);
  static const Color disputedDark = Color(0xFFF0B82B);
  static const Color falseColorDark = Color(0xFFEB6A6A);
  static const Color infoDark = Color(0xFF5B9CFF);
  static const Color aiDark = Color(0xFF9B82FF);

  // ── Leaning scale (editorial, abstract positions) ─────────────────────────
  static const Color leanLeft = Color(0xFF3D5AFE);
  static const Color leanLeftDark = Color(0xFF6B83FF);
  static const Color leanCenter = Color(0xFF7A8699);
  static const Color leanCenterDark = Color(0xFF9AA6BC);
  static const Color leanRight = Color(0xFFF4663A);
  static const Color leanRightDark = Color(0xFFFF8A66);
}

class AppColorScheme {
  final Color bg;

  /// What a page's Scaffold is painted with: transparent in both themes, where
  /// every page route paints the app's background artwork behind its page (see
  /// `AppBackdrop`).
  final Color page;

  /// A warm counterpoint to [accent], for the odd word that should stand out.
  final Color highlight;
  final Color surface;
  final Color surface2;
  final Color border;
  final Color ink;
  final Color inkSoft;
  final Color inkFaint;
  final Color accent;
  final Color accentSoft;
  final Color onAccent;
  final Color verified;
  final Color disputed;
  final Color falseColor;
  final Color info;
  final Color ai;
  final Color left;
  final Color center;
  final Color right;

  const AppColorScheme({
    required this.bg,
    required this.page,
    required this.highlight,
    required this.surface,
    required this.surface2,
    required this.border,
    required this.ink,
    required this.inkSoft,
    required this.inkFaint,
    required this.accent,
    required this.accentSoft,
    required this.onAccent,
    required this.verified,
    required this.disputed,
    required this.falseColor,
    required this.info,
    required this.ai,
    required this.left,
    required this.center,
    required this.right,
  });

  static const AppColorScheme light = AppColorScheme(
    bg: AppColors.bgLight,
    page: Color(0x00000000),
    highlight: AppColors.highlightLight,
    surface: AppColors.surfaceLight,
    surface2: AppColors.surface2Light,
    border: AppColors.borderLight,
    ink: AppColors.inkLight,
    inkSoft: AppColors.inkSoftLight,
    inkFaint: AppColors.inkFaintLight,
    accent: AppColors.accentLight,
    accentSoft: AppColors.accentSoftLight,
    onAccent: AppColors.onAccentLight,
    verified: AppColors.verifiedLight,
    disputed: AppColors.disputedLight,
    falseColor: AppColors.falseColorLight,
    info: AppColors.infoLight,
    ai: AppColors.aiLight,
    left: AppColors.leanLeft,
    center: AppColors.leanCenter,
    right: AppColors.leanRight,
  );

  static const AppColorScheme dark = AppColorScheme(
    bg: AppColors.bgDark,
    page: Color(0x00000000),
    highlight: AppColors.highlightDark,
    surface: AppColors.surfaceDark,
    surface2: AppColors.surface2Dark,
    border: AppColors.borderDark,
    ink: AppColors.inkDark,
    inkSoft: AppColors.inkSoftDark,
    inkFaint: AppColors.inkFaintDark,
    accent: AppColors.accentDark,
    accentSoft: AppColors.accentSoftDark,
    onAccent: AppColors.onAccentDark,
    verified: AppColors.verifiedDark,
    disputed: AppColors.disputedDark,
    falseColor: AppColors.falseColorDark,
    info: AppColors.infoDark,
    ai: AppColors.aiDark,
    left: AppColors.leanLeftDark,
    center: AppColors.leanCenterDark,
    right: AppColors.leanRightDark,
  );

  Color leaningColor(String lean) {
    switch (lean.toLowerCase()) {
      case 'left':
        return left;
      case 'right':
        return right;
      default:
        return center;
    }
  }
}
