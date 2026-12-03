import 'package:flutter/material.dart';
import '../core/theme/mizan_theme.dart';

class MizanLogo extends StatelessWidget {
  final double height;
  final bool isDark;
  final bool isAr;

  const MizanLogo({super.key, this.height = 30, this.isDark = true, this.isAr = true});

  @override
  Widget build(BuildContext context) {
    final textColor = isDark ? Colors.white : MizanColors.charcoal;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CustomPaint(size: Size(height * 1.23, height), painter: _MizanMarkPainter()),
          const SizedBox(width: 10),
          Text(
            isAr ? 'ميزان' : 'Mizan',
            style: TextStyle(fontSize: height * 0.78, fontWeight: FontWeight.w700, color: textColor, height: 1.0),
          ),
          const SizedBox(width: 5),
          Text(
            'AI',
            style: TextStyle(fontSize: height * 0.44, fontWeight: FontWeight.w700, color: MizanColors.emerald, letterSpacing: 0.6),
          ),
        ],
      ),
    );
  }
}

class _MizanMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = MizanColors.emerald..style = PaintingStyle.fill;
    final sx = size.width / 64.0;
    final sy = size.height / 52.0;

    final left = Path()
      ..moveTo(2 * sx, 2 * sy)..lineTo(16 * sx, 2 * sy)..lineTo(29 * sx, 24 * sy)
      ..lineTo(29 * sx, 40 * sy)..lineTo(15 * sx, 24 * sy)..lineTo(15 * sx, 50 * sy)
      ..lineTo(2 * sx, 50 * sy)..close();

    final right = Path()
      ..moveTo(62 * sx, 2 * sy)..lineTo(48 * sx, 2 * sy)..lineTo(35 * sx, 24 * sy)
      ..lineTo(35 * sx, 40 * sy)..lineTo(49 * sx, 24 * sy)..lineTo(49 * sx, 50 * sy)
      ..lineTo(62 * sx, 50 * sy)..close();

    canvas.drawPath(left, paint);
    canvas.drawPath(right, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
