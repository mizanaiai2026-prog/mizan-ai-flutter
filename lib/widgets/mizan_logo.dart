import 'package:flutter/material.dart';
import '../core/theme/mizan_theme.dart';

class MizanLogo extends StatelessWidget {
  final double height;
  final bool? isDark;
  final bool isAr;
  final bool withBadge;
  final bool markOnly;

  const MizanLogo({
    super.key,
    this.height = 32,
    this.isDark,
    this.isAr = true,
    this.withBadge = true,
    this.markOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    final dark = isDark ?? (Theme.of(context).brightness == Brightness.dark);
    final textColor = dark ? Colors.white : MizanColors.textLight;

    final markWidget = withBadge
        ? Container(
            width: height * 1.08,
            height: height * 1.08,
            padding: EdgeInsets.all(height * 0.16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF3B82F6), MizanColors.royalBlue, Color(0xFF0A2E9E)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(height * 0.34),
              border: Border.all(color: Colors.white.withOpacity(0.3), width: 1),
              boxShadow: [
                BoxShadow(
                  color: MizanColors.royalBlue.withOpacity(0.32),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: CustomPaint(painter: _MizanMarkPainter(strokeColor: Colors.white)),
          )
        : CustomPaint(
            size: Size(height * 1.05, height * 1.05),
            painter: _MizanMarkPainter(strokeColor: dark ? Colors.white : MizanColors.royalBlue),
          );

    if (markOnly) return markWidget;

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          markWidget,
          const SizedBox(width: 10),
          Text(
            isAr ? 'ميزان' : 'Mizan',
            style: TextStyle(
              fontSize: height * 0.72,
              fontWeight: FontWeight.w800,
              color: textColor,
              height: 1.0,
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: MizanColors.emerald.withOpacity(0.16),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              'AI',
              style: TextStyle(
                fontSize: height * 0.36,
                fontWeight: FontWeight.w800,
                color: MizanColors.emerald,
                letterSpacing: 0.6,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MizanMarkPainter extends CustomPainter {
  final Color strokeColor;
  _MizanMarkPainter({required this.strokeColor});

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 64.0;
    final sy = size.height / 64.0;

    final emeraldPaint = Paint()
      ..color = MizanColors.emeraldBright
      ..style = PaintingStyle.fill;

    // 1. Top 4-Point Emerald AI Spark
    final star = Path()
      ..moveTo(32 * sx, 7 * sy)
      ..lineTo(34.6 * sx, 13.4 * sy)
      ..lineTo(41 * sx, 16 * sy)
      ..lineTo(34.6 * sx, 18.6 * sy)
      ..lineTo(32 * sx, 25 * sy)
      ..lineTo(29.4 * sx, 18.6 * sy)
      ..lineTo(23 * sx, 16 * sy)
      ..lineTo(29.4 * sx, 13.4 * sy)
      ..close();
    canvas.drawPath(star, emeraldPaint);

    // 2. Twin Fulcrum Balance Dots
    canvas.drawCircle(Offset(12 * sx, 22 * sy), 3.4 * sx, emeraldPaint);
    canvas.drawCircle(Offset(52 * sx, 22 * sy), 3.4 * sx, emeraldPaint);

    // 3. Balanced M-Scale Pillars
    final mStroke = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.4 * sx
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final mPath = Path()
      ..moveTo(12 * sx, 46 * sy)
      ..lineTo(12 * sx, 27 * sy)
      ..lineTo(24 * sx, 38.5 * sy)
      ..lineTo(32 * sx, 29.5 * sy)
      ..lineTo(40 * sx, 38.5 * sy)
      ..lineTo(52 * sx, 27 * sy)
      ..lineTo(52 * sx, 46 * sy);
    canvas.drawPath(mPath, mStroke);

    // 4. Base Equilibrium Line
    final baseStroke = Paint()
      ..color = strokeColor == Colors.white
          ? Colors.white.withOpacity(0.55)
          : MizanColors.emerald
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.2 * sx
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(9 * sx, 54 * sy), Offset(55 * sx, 54 * sy), baseStroke);
  }

  @override
  bool shouldRepaint(covariant _MizanMarkPainter oldDelegate) =>
      oldDelegate.strokeColor != strokeColor;
}
