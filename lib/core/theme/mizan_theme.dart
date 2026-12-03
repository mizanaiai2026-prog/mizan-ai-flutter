import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class MizanColors {
  // Exact Figma Dark Mode Palette
  static const Color charcoal = Color(0xFF0B0F14);
  static const Color darkSurface = Color(0xFF121821);
  static const Color darkSurface2 = Color(0xFF161E29);
  static const Color darkBorder = Color(0xFF1F2937);
  static const Color heroTop = Color(0xFF111C2D);
  static const Color heroBottom = Color(0xFF0C131F);

  // Exact Figma Light Mode Palette
  static const Color lightBg = Color(0xFFF6F8FB);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFE5EAF2);

  // Brand Accents
  static const Color emerald = Color(0xFF10B981);
  static const Color emeraldSoft = Color(0xFF133A2E);
  static const Color royalBlue = Color(0xFF2563EB);
  static const Color gold = Color(0xFFE5C07B);
  static const Color goldBg = Color(0xFF2A2416);
  static const Color danger = Color(0xFFEF4444);

  // Text
  static const Color textDark = Color(0xFFF8FAFC);
  static const Color textLight = Color(0xFF0F172A);
  static const Color mutedDark = Color(0xFF8B99AE);
  static const Color mutedLight = Color(0xFF64748B);
}

class MizanTheme {
  static ThemeData darkTheme() {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: MizanColors.charcoal,
      colorScheme: const ColorScheme.dark(
        primary: MizanColors.emerald,
        onPrimary: MizanColors.charcoal,
        secondary: MizanColors.royalBlue,
        surface: MizanColors.darkSurface,
        error: MizanColors.danger,
      ),
      textTheme: GoogleFonts.alexandriaTextTheme(base.textTheme).apply(
        bodyColor: MizanColors.textDark,
        displayColor: MizanColors.textDark,
      ),
      dividerColor: MizanColors.darkBorder,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: MizanColors.darkSurface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: MizanColors.darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: MizanColors.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: MizanColors.emerald, width: 1.4),
        ),
      ),
    );
  }

  static ThemeData lightTheme() {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: MizanColors.lightBg,
      colorScheme: const ColorScheme.light(
        primary: MizanColors.emerald,
        onPrimary: MizanColors.charcoal,
        secondary: MizanColors.royalBlue,
        surface: MizanColors.lightSurface,
        error: MizanColors.danger,
      ),
      textTheme: GoogleFonts.alexandriaTextTheme(base.textTheme).apply(
        bodyColor: MizanColors.textLight,
        displayColor: MizanColors.textLight,
      ),
      dividerColor: MizanColors.lightBorder,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: MizanColors.lightSurface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: MizanColors.lightBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: MizanColors.lightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: MizanColors.emerald, width: 1.4),
        ),
      ),
    );
  }
}
