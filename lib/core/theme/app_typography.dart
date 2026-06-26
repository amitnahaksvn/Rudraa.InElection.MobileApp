import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTypography {
  static TextStyle display(Color color) => GoogleFonts.publicSans(
        fontSize: 30,
        fontWeight: FontWeight.w700,
        color: color,
        letterSpacing: -0.02 * 30,
        height: 1.08,
      );

  static TextStyle headline(Color color, {double size = 24}) =>
      GoogleFonts.publicSans(
        fontSize: size,
        fontWeight: FontWeight.w700,
        color: color,
        letterSpacing: -0.018 * size,
        height: 1.12,
      );

  static TextStyle hook(Color color) => GoogleFonts.lora(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        color: color,
        height: 1.45,
      );

  static TextStyle body(Color color, {double size = 15}) => GoogleFonts.publicSans(
        fontSize: size,
        fontWeight: FontWeight.w400,
        color: color,
        height: 1.47,
      );

  static TextStyle bodyMed(Color color, {double size = 15}) => GoogleFonts.publicSans(
        fontSize: size,
        fontWeight: FontWeight.w600,
        color: color,
      );

  static TextStyle caption(Color color) => GoogleFonts.publicSans(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        color: color,
        height: 1.38,
      );

  static TextStyle mono(Color color, {double size = 11}) => GoogleFonts.robotoMono(
        fontSize: size,
        fontWeight: FontWeight.w500,
        color: color,
        letterSpacing: 0.12 * size,
      );

  static TextStyle monoLabel(Color color, {double size = 10}) => GoogleFonts.robotoMono(
        fontSize: size,
        fontWeight: FontWeight.w600,
        color: color,
        letterSpacing: 0.14 * size,
      );

  static TextStyle data(Color color, {double size = 13}) => GoogleFonts.robotoMono(
        fontSize: size,
        fontWeight: FontWeight.w500,
        color: color,
      );
}
