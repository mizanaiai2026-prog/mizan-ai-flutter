import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class MizanColors {
  static const Color charcoal = Color(0xFF0D1117);
  static const Color darkSurface = Color(0xFF14191F);
  static const Color darkBorder = Color(0xFF222B36);
  static const Color heroNavy = Color(0xFF121926);

  static const Color lightBg = Color(0xFFF7F8FA);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFE5E9F0);

  static const Color emerald = Color(0xFF10B981);
  static const Color royalBlue = Color(0xFF2563EB);
  static const Color gold = Color(0xFFE5C07B);
  static const Color danger = Color(0xFFD94E4E);
  static const Color mutedDark = Color(0xFF94A3B8);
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
        bodyColor: const Color(0xFFF5F7FA),
        displayColor: const Color(0xFFF5F7FA),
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
        bodyColor: MizanColors.charcoal,
        displayColor: MizanColors.charcoal,
      ),
    );
  }
}
