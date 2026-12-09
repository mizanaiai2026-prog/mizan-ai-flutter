import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class MizanColors {
  MizanColors._();

  // Royal-Blue Brand Gradient Palette
  static const Color royalDarkest = Color(0xFF04175E);
  static const Color royalNavy = Color(0xFF062385);
  static const Color royalDeep = Color(0xFF1037B5);
  static const Color royalPrimary = Color(0xFF2563EB);
  static const Color royalBright = Color(0xFF4F86FF);
  static const Color royalSoftTint = Color(0xFFE8EFFF);

  // Dark Navy Accent Cards (Monthly Wrapped, Active Segmented Pill, Annual Tier)
  static const Color inkNavy = Color(0xFF0B1220);
  static const Color inkNavyElevated = Color(0xFF121C32);

  // Light & Dark Surfaces
  static const Color lightCanvas = Color(0xFFF2F4F8);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightChip = Color(0xFFEEF1F6);
  static const Color lightBorder = Color(0xFFE2E8F0);
  static const Color lightText = Color(0xFF0F172A);
  static const Color lightMuted = Color(0xFF64748B);

  static const Color darkCanvas = Color(0xFF0B0F14);
  static const Color darkSurface = Color(0xFF121822);
  static const Color darkChip = Color(0xFF1B2332);
  static const Color darkBorder = Color(0xFF232E42);
  static const Color darkText = Color(0xFFF8FAFC);
  static const Color darkMuted = Color(0xFF94A3B8);

  // Semantic Accents
  static const Color emerald = Color(0xFF10B981);
  static const Color emeraldBright = Color(0xFF34D399);
  static const Color gold = Color(0xFFF59E0B);
  static const Color goldSoft = Color(0xFFFCD34D);
  static const Color rose = Color(0xFFEF4444);
  static const Color violet = Color(0xFF7C3AED);
  static const Color googlePlayGreen = Color(0xFF00875F);
}

class MizanTheme {
  MizanTheme._();

  static ThemeData buildLight() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: MizanColors.lightCanvas,
      colorScheme: const ColorScheme.light(
        primary: MizanColors.royalPrimary,
        secondary: MizanColors.emerald,
        surface: MizanColors.lightSurface,
        error: MizanColors.rose,
      ),
    );
    return base.copyWith(
      textTheme: GoogleFonts.alexandriaTextTheme(base.textTheme).apply(
        bodyColor: MizanColors.lightText,
        displayColor: MizanColors.lightText,
      ),
      dividerColor: MizanColors.lightBorder,
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: MizanColors.inkNavy,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    );
  }

  static ThemeData buildDark() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: MizanColors.darkCanvas,
      colorScheme: const ColorScheme.dark(
        primary: MizanColors.royalBright,
        secondary: MizanColors.emeraldBright,
        surface: MizanColors.darkSurface,
        error: MizanColors.rose,
      ),
    );
    return base.copyWith(
      textTheme: GoogleFonts.alexandriaTextTheme(base.textTheme).apply(
        bodyColor: MizanColors.darkText,
        displayColor: MizanColors.darkText,
      ),
      dividerColor: MizanColors.darkBorder,
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: MizanColors.darkChip,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    );
  }
}

extension MizanThemeContext on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get canvasColor =>
      isDark ? MizanColors.darkCanvas : MizanColors.lightCanvas;
  Color get surfaceColor =>
      isDark ? MizanColors.darkSurface : MizanColors.lightSurface;
  Color get chipColor => isDark ? MizanColors.darkChip : MizanColors.lightChip;
  Color get borderColor =>
      isDark ? MizanColors.darkBorder : MizanColors.lightBorder;
  Color get textPrimary =>
      isDark ? MizanColors.darkText : MizanColors.lightText;
  Color get textMuted =>
      isDark ? MizanColors.darkMuted : MizanColors.lightMuted;
}

/// Real Gaussian blur wrapper activated by the Eye button or Shake-to-Blur.
class PrivacyBlur extends StatelessWidget {
  final bool enabled;
  final Widget child;
  final double sigma;

  const PrivacyBlur({
    super.key,
    required this.enabled,
    required this.child,
    this.sigma = 9.0,
  });

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    return ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
      child: Opacity(
        opacity: 0.88,
        child: child,
      ),
    );
  }
}

/// Translucent glassmorphism container used on Royal-Blue headers and Profile.
class FrostedGlassBox extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color? tintColor;
  final Color? borderColor;
  final double blurSigma;

  const FrostedGlassBox({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.borderRadius = 26,
    this.tintColor,
    this.borderColor,
    this.blurSigma = 16,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: tintColor ?? Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(
              color: borderColor ?? Colors.white.withValues(alpha: 0.24),
              width: 1.1,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Elevated rounded-26px white/dark card matching the Figma surface design.
class SurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final Color? color;
  final Border? border;
  final VoidCallback? onTap;

  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.margin,
    this.borderRadius = 26,
    this.color,
    this.border,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final box = Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? context.surfaceColor,
        borderRadius: BorderRadius.circular(borderRadius),
        border: border ??
            Border.all(
              color: isDark
                  ? MizanColors.darkBorder
                  : Colors.black.withValues(alpha: 0.04),
            ),
        boxShadow: isDark
            ? const []
            : [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.045),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
      ),
      child: child,
    );
    if (onTap == null) return box;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: box,
    );
  }
}

/// 3D glossy Royal-Blue squircle icon badge used across Hub, Wallets & Cards.
class GlossyIconBadge extends StatelessWidget {
  final IconData icon;
  final double size;
  final Color baseColor;
  final Color iconColor;
  final double borderRadius;

  const GlossyIconBadge({
    super.key,
    required this.icon,
    this.size = 46,
    this.baseColor = MizanColors.royalPrimary,
    this.iconColor = Colors.white,
    this.borderRadius = 16,
  });

  @override
  Widget build(BuildContext context) {
    final darker = Color.lerp(baseColor, Colors.black, 0.25) ?? baseColor;
    final lighter = Color.lerp(baseColor, Colors.white, 0.28) ?? baseColor;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [lighter, baseColor, darker],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.28),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: baseColor.withValues(alpha: 0.28),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Center(
        child: Icon(
          icon,
          color: iconColor,
          size: size * 0.48,
        ),
      ),
    );
  }
}

/// 3D Stacked Glowing Blue Mizan Coins illustration (Home Wrapped & Hub Hero).
class StackedCoinsIllustration extends StatelessWidget {
  final double width;
  final double height;

  const StackedCoinsIllustration({
    super.key,
    this.width = 76,
    this.height = 68,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: _StackedCoinsPainter(),
      ),
    );
  }
}

class _StackedCoinsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width * 0.5;
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF60A5FA).withValues(alpha: 0.42),
          const Color(0xFF2563EB).withValues(alpha: 0.0),
        ],
      ).createShader(
        Rect.fromCircle(
          center: Offset(cx, size.height * 0.52),
          radius: size.width * 0.52,
        ),
      );
    canvas.drawCircle(
      Offset(cx, size.height * 0.52),
      size.width * 0.52,
      glowPaint,
    );

    final coinRx = size.width * 0.36;
    final coinRy = size.height * 0.145;
    final thickness = size.height * 0.11;
    final centersY = [
      size.height * 0.72,
      size.height * 0.52,
      size.height * 0.32,
    ];
    final offsetsX = [
      cx - size.width * 0.03,
      cx + size.width * 0.04,
      cx - size.width * 0.01,
    ];

    for (var i = 0; i < 3; i++) {
      final x = offsetsX[i];
      final y = centersY[i];

      // Side cylinder thickness
      final sideRect =
          Rect.fromLTRB(x - coinRx, y, x + coinRx, y + thickness);
      final sidePath = Path()
        ..moveTo(x - coinRx, y)
        ..lineTo(x - coinRx, y + thickness)
        ..arcTo(
          Rect.fromCenter(
            center: Offset(x, y + thickness),
            width: coinRx * 2,
            height: coinRy * 2,
          ),
          math.pi,
          -math.pi,
          false,
        )
        ..lineTo(x + coinRx, y)
        ..close();

      final sidePaint = Paint()
        ..shader = const LinearGradient(
          colors: [
            Color(0xFF0E34A0),
            Color(0xFF2563EB),
            Color(0xFF08206B),
          ],
        ).createShader(sideRect);
      canvas.drawPath(sidePath, sidePaint);

      // Top face ellipse
      final topRect = Rect.fromCenter(
        center: Offset(x, y),
        width: coinRx * 2,
        height: coinRy * 2,
      );
      final topPaint = Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF93C5FD),
            Color(0xFF3B82F6),
            Color(0xFF1D4ED8),
          ],
        ).createShader(topRect);
      canvas.drawOval(topRect, topPaint);

      final rimPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: 0.55);
      canvas.drawOval(topRect.deflate(1.2), rimPaint);
    }

    // Emerald & white AI spark dots around the top coin
    final sparkPaint = Paint()..color = MizanColors.emeraldBright;
    canvas.drawCircle(
      Offset(cx + coinRx + 5, size.height * 0.20),
      2.6,
      sparkPaint,
    );
    canvas.drawCircle(
      Offset(cx - coinRx - 4, size.height * 0.36),
      1.9,
      Paint()..color = Colors.white.withValues(alpha: 0.8),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Reusable Royal-Blue gradient top header for sub-screens matching Figma 15–46.
class RoyalHeroHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget? heroCard;
  final VoidCallback? onBack;

  const RoyalHeroHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.heroCard,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            MizanColors.royalNavy,
            MizanColors.royalPrimary,
            MizanColors.royalBright,
            isDark ? MizanColors.darkCanvas : MizanColors.lightCanvas,
          ],
          stops: const [0.0, 0.45, 0.78, 1.0],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  GestureDetector(
                    onTap: onBack ?? () => Navigator.of(context).maybePop(),
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.25),
                        ),
                      ),
                      child: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (subtitle != null && subtitle!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              subtitle!,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.80),
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (trailing != null)
                    trailing!
                  else
                    const SizedBox(width: 42, height: 42),
                ],
              ),
              if (heroCard != null) ...[
                const SizedBox(height: 16),
                heroCard!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
