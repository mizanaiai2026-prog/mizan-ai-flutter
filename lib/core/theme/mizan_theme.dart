import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class MizanColors {
  static const Color charcoal = Color(0xFF0B0F14);
  static const Color darkSurface = Color(0xFF121821);
  static const Color darkSurface2 = Color(0xFF17202D);
  static const Color darkBorder = Color(0xFF1F2937);

  // Kiwe-Inspired Redesign 2.0 Royal Blue Palette
  static const Color royalBlueDark = Color(0xFF07268A);
  static const Color royalBlue = Color(0xFF2563EB);
  static const Color royalBlueLight = Color(0xFF4F86FF);
  static const Color heroTop = Color(0xFF0A2E9E);
  static const Color heroBottom = Color(0xFF1D4ED8);

  static const Color lightBg = Color(0xFFF2F4F8);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFE4E9F2);

  static const Color emerald = Color(0xFF10B981);
  static const Color emeraldBright = Color(0xFF34D399);
  static const Color emeraldSoft = Color(0xFF133A2E);
  static const Color playGreen = Color(0xFF00875F);
  static const Color gold = Color(0xFFE5C07B);
  static const Color goldBg = Color(0xFF2A2416);
  static const Color danger = Color(0xFFD94E4E);

  static const Color textDark = Color(0xFFF8FAFC);
  static const Color textLight = Color(0xFF0B1220);
  static const Color mutedDark = Color(0xFF8B99AE);
  static const Color mutedLight = Color(0xFF64748B);

  static Color fg(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? textDark : textLight;

  static Color muted(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? mutedDark : mutedLight;

  static Color surface(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? darkSurface : lightSurface;

  static Color border(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? darkBorder : lightBorder;
}

/// Real native Gaussian Blur widget for hiding financial numbers & bystanders privacy
class PrivacyBlur extends StatelessWidget {
  final bool hidden;
  final Widget child;
  final double sigma;

  const PrivacyBlur({
    super.key,
    required this.hidden,
    required this.child,
    this.sigma = 9.5,
  });

  @override
  Widget build(BuildContext context) {
    if (!hidden) return child;
    return ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
      child: child,
    );
  }
}

/// Frosted Glassmorphism Card (Redesign 2.0 Hero & Quick Action Containers)
class MizanGlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? tint;
  final Color? borderColor;

  const MizanGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.radius = 28,
    this.tint,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: tint ?? Colors.white.withOpacity(0.16),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: borderColor ?? Colors.white.withOpacity(0.28),
              width: 1.1,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// 3D Glossy Rounded Icon Tile (Kiwe-Inspired Hub & Feature Tiles)
class MizanGlossyIconTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  final double iconSize;

  const MizanGlossyIconTile({
    super.key,
    required this.icon,
    this.color = MizanColors.royalBlue,
    this.size = 44,
    this.iconSize = 22,
  });

  @override
  Widget build(BuildContext context) {
    final topColor = Color.lerp(color, Colors.white, 0.25) ?? color;
    final bottomColor = Color.lerp(color, Colors.black, 0.22) ?? color;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [topColor, color, bottomColor],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(size * 0.36),
        border: Border.all(color: Colors.white.withOpacity(0.32), width: 0.9),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.28),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Icon(icon, color: Colors.white, size: iconSize),
    );
  }
}

class MizanTheme {
  static ThemeData darkTheme() {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: MizanColors.charcoal,
      colorScheme: const ColorScheme.dark(
        primary: MizanColors.royalBlue,
        onPrimary: Colors.white,
        secondary: MizanColors.emerald,
        surface: MizanColors.darkSurface,
        error: MizanColors.danger,
      ),
      textTheme: GoogleFonts.alexandriaTextTheme(base.textTheme).apply(
        bodyColor: MizanColors.textDark,
        displayColor: MizanColors.textDark,
      ),
      iconTheme: const IconThemeData(color: MizanColors.textDark),
      dividerColor: MizanColors.darkBorder,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: MizanColors.darkSurface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: MizanColors.darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: MizanColors.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: MizanColors.royalBlueLight, width: 1.5),
        ),
      ),
    );
  }

  static ThemeData lightTheme() {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: MizanColors.lightBg,
      colorScheme: const ColorScheme.light(
        primary: MizanColors.royalBlue,
        onPrimary: Colors.white,
        secondary: MizanColors.emerald,
        surface: MizanColors.lightSurface,
        error: MizanColors.danger,
      ),
      textTheme: GoogleFonts.alexandriaTextTheme(base.textTheme).apply(
        bodyColor: MizanColors.textLight,
        displayColor: MizanColors.textLight,
      ),
      iconTheme: const IconThemeData(color: MizanColors.textLight),
      dividerColor: MizanColors.lightBorder,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: MizanColors.lightSurface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: MizanColors.lightBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: MizanColors.lightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: MizanColors.royalBlue, width: 1.5),
        ),
      ),
    );
  }
}
