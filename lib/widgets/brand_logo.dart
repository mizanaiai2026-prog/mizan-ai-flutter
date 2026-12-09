import 'package:flutter/material.dart';

import '../core/config/app_config.dart';
import '../core/theme/app_theme.dart';

/// Geometric vector brand mark: Balanced M-Scale pillars + twin fulcrum dots + Emerald AI Spark.
class MizanLogo extends StatelessWidget {
  final double size;
  final bool withContainer;
  final Color? markColor;

  const MizanLogo({
    super.key,
    this.size = 56,
    this.withContainer = true,
    this.markColor,
  });

  @override
  Widget build(BuildContext context) {
    final painter = CustomPaint(
      size: Size.square(withContainer ? size * 0.64 : size),
      painter: _MizanMarkPainter(
        primaryColor: markColor ?? Colors.white,
      ),
    );

    if (!withContainer) {
      return SizedBox(width: size, height: size, child: Center(child: painter));
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF4F86FF),
            MizanColors.royalPrimary,
            MizanColors.royalNavy,
          ],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.32),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: MizanColors.royalPrimary.withValues(alpha: 0.36),
            blurRadius: size * 0.32,
            offset: Offset(0, size * 0.12),
          ),
        ],
      ),
      child: Center(child: painter),
    );
  }
}

class _MizanMarkPainter extends CustomPainter {
  final Color primaryColor;

  const _MizanMarkPainter({required this.primaryColor});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = (w * 0.115).clamp(2.2, 7.5);

    // 1. Balanced M-Scale Pillars & V-Beam
    final mPaint = Paint()
      ..color = primaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final mPath = Path()
      ..moveTo(w * 0.18, h * 0.77)
      ..lineTo(w * 0.18, h * 0.33)
      ..lineTo(w * 0.50, h * 0.58)
      ..lineTo(w * 0.82, h * 0.33)
      ..lineTo(w * 0.82, h * 0.77);
    canvas.drawPath(mPath, mPaint);

    // 2. Equilibrium Base Line
    final basePaint = Paint()
      ..color = primaryColor.withValues(alpha: 0.48)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke * 0.62
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(w * 0.28, h * 0.90),
      Offset(w * 0.72, h * 0.90),
      basePaint,
    );

    // 3. Twin Balance Pan Dots
    final dotPaint = Paint()..color = primaryColor.withValues(alpha: 0.92);
    canvas.drawCircle(Offset(w * 0.08, h * 0.52), stroke * 0.42, dotPaint);
    canvas.drawCircle(Offset(w * 0.92, h * 0.52), stroke * 0.42, dotPaint);

    // 4. 4-Point Emerald AI Spark above Center Fulcrum
    final cx = w * 0.50;
    final cy = h * 0.15;
    final rOuter = w * 0.13;
    final rInner = rOuter * 0.36;
    final sparkPath = Path()
      ..moveTo(cx, cy - rOuter)
      ..quadraticBezierTo(cx + rInner, cy - rInner, cx + rOuter, cy)
      ..quadraticBezierTo(cx + rInner, cy + rInner, cx, cy + rOuter)
      ..quadraticBezierTo(cx - rInner, cy + rInner, cx - rOuter, cy)
      ..quadraticBezierTo(cx - rInner, cy - rInner, cx, cy - rOuter)
      ..close();
    canvas.drawPath(
      sparkPath,
      Paint()..color = MizanColors.emeraldBright,
    );
  }

  @override
  bool shouldRepaint(covariant _MizanMarkPainter oldDelegate) =>
      oldDelegate.primaryColor != primaryColor;
}

/// Animated Royal-Blue Splash Screen (Screen 09 — First Release v1.0.0).
class MotionSplashView extends StatefulWidget {
  final bool isAr;

  const MotionSplashView({super.key, this.isAr = true});

  @override
  State<MotionSplashView> createState() => _MotionSplashViewState();
}

class _MotionSplashViewState extends State<MotionSplashView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    )..repeat(reverse: true);
    _scale = Tween<double>(begin: 0.96, end: 1.04).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              MizanColors.royalDarkest,
              MizanColors.royalNavy,
              MizanColors.royalPrimary,
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),
              ScaleTransition(
                scale: _scale,
                child: const MizanLogo(size: 92),
              ),
              const SizedBox(height: 22),
              Text(
                widget.isAr ? AppConfig.appNameAr : AppConfig.appNameEn,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                widget.isAr
                    ? 'توازنك المالي.. بذكاء ووضوح'
                    : 'Your Financial Balance.. Smart & Clear',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.80),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.2),
                  ),
                ),
                child: Text(
                  widget.isAr
                      ? 'الإصدار الأول · v${AppConfig.appVersion}'
                      : 'First Release · v${AppConfig.appVersion}',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.88),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 26),
            ],
          ),
        ),
      ),
    );
  }
}
