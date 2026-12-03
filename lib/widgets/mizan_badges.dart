import 'package:flutter/material.dart';
import '../core/theme/mizan_theme.dart';

class BankLogoBadge extends StatelessWidget {
  final String name;
  final String? type;

  const BankLogoBadge({super.key, required this.name, this.type});

  @override
  Widget build(BuildContext context) {
    final n = name.toLowerCase();
    Color bg = MizanColors.emerald.withOpacity(0.15);
    Color fg = MizanColors.emerald;
    String code = 'EGP';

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
    } else if (type != 'cash' && !n.contains('كاش')) {
      bg = MizanColors.royalBlue.withOpacity(0.18); fg = MizanColors.royalBlue;
      code = name.trim().length >= 2 ? name.trim().substring(0, 2).toUpperCase() : 'BK';
    }

    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      alignment: Alignment.center,
      child: Text(code, style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 11)),
    );
  }
}

class SubServiceBadge extends StatelessWidget {
  final String name;
  const SubServiceBadge({super.key, required this.name});

  @override
  Widget build(BuildContext context) {
    final n = name.toLowerCase();
    Color bg = MizanColors.emerald.withOpacity(0.15);
    Color fg = MizanColors.emerald;
    String code = 'SUB';

    if (n.contains('adobe')) { bg = const Color(0xFFFF0000); fg = Colors.white; code = 'Ai'; }
    else if (n.contains('chatgpt')) { bg = const Color(0xFF10A37F); fg = Colors.white; code = 'GPT'; }
    else if (n.contains('netflix')) { bg = const Color(0xFFE50914); fg = Colors.white; code = 'N'; }
    else if (n.contains('google')) { bg = const Color(0xFF4285F4); fg = Colors.white; code = 'G1'; }
    else if (n.contains('youtube')) { bg = const Color(0xFFFF0000); fg = Colors.white; code = 'YT'; }
    else if (n.contains('spotify')) { bg = const Color(0xFF1DB954); fg = MizanColors.charcoal; code = 'SP'; }
    else if (n.contains('shahid') || n.contains('شاهد')) { bg = const Color(0xFF00C853); fg = MizanColors.charcoal; code = 'SH'; }
    else if (n.contains('internet') || n.contains('إنترنت')) { bg = MizanColors.royalBlue; fg = Colors.white; code = 'WiFi'; }
    else if (n.contains('gym') || n.contains('جيم')) { bg = MizanColors.gold; fg = MizanColors.charcoal; code = 'GYM'; }

    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      alignment: Alignment.center,
      child: Text(code, style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 10)),
    );
  }
}
