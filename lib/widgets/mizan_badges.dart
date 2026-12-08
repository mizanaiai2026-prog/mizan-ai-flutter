import 'package:flutter/material.dart';
import '../core/theme/mizan_theme.dart';

Widget mizanCard(
  BuildContext context, {
  required Widget child,
  EdgeInsets? padding,
  Color? borderColor,
  Color? bg,
  double radius = 24,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return Container(
    padding: padding ?? const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: bg ?? (isDark ? MizanColors.darkSurface : MizanColors.lightSurface),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: borderColor ??
            (isDark ? MizanColors.darkBorder : MizanColors.lightBorder.withOpacity(0.85)),
      ),
      boxShadow: isDark
          ? null
          : const [
              BoxShadow(
                color: Color(0x0C0A1221),
                blurRadius: 24,
                offset: Offset(0, 8),
              ),
            ],
    ),
    child: child,
  );
}

class BankLogoBadge extends StatelessWidget {
  final String name;
  final String? type;

  const BankLogoBadge({super.key, required this.name, this.type});

  @override
  Widget build(BuildContext context) {
    final n = name.toLowerCase();
    Color bg = MizanColors.royalBlue.withOpacity(0.12);
    Color fg = MizanColors.royalBlue;
    String code = 'CASH';

    if (n.contains('الأهلي') || n.contains('الاهلي') || n.contains('nbe')) {
      bg = const Color(0xFF006B3F); fg = const Color(0xFFF5C542); code = 'NBE';
    } else if (n.contains('مصر') || n.contains('misr') || n.contains('bm')) {
      bg = const Color(0xFF8B1D3D); fg = const Color(0xFFF5C542); code = 'BM';
    } else if (n.contains('cib') || n.contains('التجاري')) {
      bg = const Color(0xFF004B87); fg = Colors.white; code = 'CIB';
    } else if (n.contains('qnb') || n.contains('قطر')) {
      bg = const Color(0xFF5C1A52); fg = Colors.white; code = 'QNB';
    } else if (n.contains('القاهرة') || n.contains('bdc')) {
      bg = const Color(0xFFD97706); fg = Colors.white; code = 'BDC';
    } else if (n.contains('الإسكندرية') || n.contains('alex')) {
      bg = const Color(0xFF0E7490); fg = Colors.white; code = 'ALEX';
    } else if (n.contains('فودافون') || n.contains('vodafone')) {
      bg = const Color(0xFFE60000); fg = Colors.white; code = 'VF';
    } else if (n.contains('إنستاباي') || n.contains('انستاباي') || n.contains('instapay')) {
      bg = const Color(0xFF4F46E5); fg = const Color(0xFF2DD4BF); code = 'IP';
    } else if (n.contains('تيلدا') || n.contains('telda')) {
      bg = Colors.black; fg = Colors.white; code = 'T';
    } else if (n.contains('أورنج') || n.contains('orange')) {
      bg = const Color(0xFFFF6600); fg = Colors.white; code = 'OR';
    } else if (n.contains('اتصالات') || n.contains('e&')) {
      bg = const Color(0xFF16A34A); fg = Colors.white; code = 'e&';
    } else if (type == 'cash' || n.contains('كاش')) {
      bg = MizanColors.emerald.withOpacity(0.14); fg = MizanColors.emerald; code = 'CASH';
    } else {
      code = name.trim().length >= 2 ? name.trim().substring(0, 2).toUpperCase() : 'BK';
    }

    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(15)),
      alignment: Alignment.center,
      child: Text(code, style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 11)),
    );
  }
}

class SubServiceBadge extends StatelessWidget {
  final String name;
  const SubServiceBadge({super.key, required this.name});

  @override
  Widget build(BuildContext context) {
    final n = name.toLowerCase();
    Color bg = MizanColors.royalBlue.withOpacity(0.12);
    Color fg = MizanColors.royalBlue;
    String code = 'SUB';

    if (n.contains('adobe') || n.contains('أدوبي')) { bg = const Color(0xFFFF0000); fg = Colors.white; code = 'Ai'; }
    else if (n.contains('chatgpt') || n.contains('شات')) { bg = const Color(0xFF10A37F); fg = Colors.white; code = 'GPT'; }
    else if (n.contains('netflix') || n.contains('نتفليكس')) { bg = const Color(0xFFE50914); fg = Colors.white; code = 'N'; }
    else if (n.contains('google')) { bg = const Color(0xFF4285F4); fg = Colors.white; code = 'G1'; }
    else if (n.contains('youtube') || n.contains('يوتيوب')) { bg = const Color(0xFFFF0000); fg = Colors.white; code = 'YT'; }
    else if (n.contains('spotify') || n.contains('سبوتيفاي')) { bg = const Color(0xFF1DB954); fg = MizanColors.charcoal; code = 'SP'; }
    else if (n.contains('shahid') || n.contains('شاهد')) { bg = const Color(0xFF00C853); fg = MizanColors.charcoal; code = 'SH'; }
    else if (n.contains('internet') || n.contains('إنترنت')) { bg = MizanColors.royalBlue; fg = Colors.white; code = 'WiFi'; }
    else if (n.contains('gym') || n.contains('جيم')) { bg = MizanColors.gold; fg = MizanColors.charcoal; code = 'GYM'; }

    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(13)),
      alignment: Alignment.center,
      child: Text(code, style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 10)),
    );
  }
}

class CategoryIconBadge extends StatelessWidget {
  final String category;
  final bool isIncome;
  const CategoryIconBadge({super.key, required this.category, this.isIncome = false});

  @override
  Widget build(BuildContext context) {
    IconData icon = isIncome ? Icons.south_west_rounded : Icons.receipt_long_rounded;
    Color accent = isIncome ? MizanColors.emerald : MizanColors.royalBlue;
    final c = category.toLowerCase();
    if (c.contains('قهوة') || c.contains('coffee')) { icon = Icons.coffee_rounded; accent = const Color(0xFFD97706); }
    else if (c.contains('أكل') || c.contains('غدا') || c.contains('food')) { icon = Icons.restaurant_rounded; accent = const Color(0xFFF59E0B); }
    else if (c.contains('مواصلات') || c.contains('transport')) { icon = Icons.directions_car_rounded; accent = MizanColors.royalBlue; }
    else if (c.contains('مرتب') || c.contains('راتب') || c.contains('salary')) { icon = Icons.account_balance_rounded; accent = MizanColors.emerald; }
    else if (c.contains('إنترنت') || c.contains('فواتير')) { icon = Icons.wifi_rounded; accent = const Color(0xFF0284C7); }
    else if (c.contains('بيت') || c.contains('مشتريات')) { icon = Icons.shopping_bag_rounded; accent = const Color(0xFF7C3AED); }
    else if (c.contains('صحة') || c.contains('health')) { icon = Icons.favorite_rounded; accent = MizanColors.danger; }

    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: accent.withOpacity(0.12),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Icon(icon, size: 20, color: accent),
    );
  }
}
