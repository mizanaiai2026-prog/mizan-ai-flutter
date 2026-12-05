import 'package:flutter/material.dart';
import '../core/theme/mizan_theme.dart';
import 'mizan_logo.dart';

class MotionIntroScreen extends StatefulWidget {
  final bool isDark;
  final bool isAr;
  final VoidCallback onFinished;

  const MotionIntroScreen({super.key, required this.isDark, required this.isAr, required this.onFinished});

  @override
  State<MotionIntroScreen> createState() => _MotionIntroScreenState();
}

class _MotionIntroScreenState extends State<MotionIntroScreen> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _scale;
  late Animation<double> _fade;
  late Animation<double> _ringScale;
  late Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
    _scale = Tween<double>(begin: 0.72, end: 1.0).animate(CurvedAnimation(parent: _ctrl, curve: const Interval(0.0, 0.55, curve: Curves.easeOutBack)));
    _fade = Tween<double>(begin: 0.0, end: 1.0).animate(CurvedAnimation(parent: _ctrl, curve: const Interval(0.15, 0.7, curve: Curves.easeIn)));
    _ringScale = Tween<double>(begin: 0.6, end: 1.55).animate(CurvedAnimation(parent: _ctrl, curve: const Interval(0.1, 0.9, curve: Curves.easeOutCubic)));
    _slide = Tween<Offset>(begin: const Offset(0, 0.35), end: Offset.zero).animate(CurvedAnimation(parent: _ctrl, curve: const Interval(0.35, 0.85, curve: Curves.easeOutCubic)));

    _ctrl.forward();
    Future.delayed(const Duration(milliseconds: 1650), () {
      if (mounted) widget.onFinished();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bg = widget.isDark ? MizanColors.charcoal : MizanColors.lightBg;
    final muted = widget.isDark ? MizanColors.mutedDark : MizanColors.mutedLight;

    return Scaffold(
      backgroundColor: bg,
      body: Center(
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (_, __) => Stack(
            alignment: Alignment.center,
            children: [
              // Animated Emerald Pulse Ring
              Opacity(
                opacity: (1.0 - _ctrl.value).clamp(0.0, 0.4),
                child: Transform.scale(
                  scale: _ringScale.value,
                  child: Container(
                    width: 150, height: 150,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: MizanColors.emerald, width: 2.5),
                    ),
                  ),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Transform.scale(
                    scale: _scale.value,
                    child: Opacity(
                      opacity: _fade.value,
                      child: MizanLogo(height: 40, isDark: widget.isDark, isAr: widget.isAr),
                    ),
                  ),
                  const SizedBox(height: 18),
                  SlideTransition(
                    position: _slide,
                    child: Opacity(
                      opacity: _fade.value,
                      child: Column(
                        children: [
                          Text(
                            widget.isAr ? 'فلوسك أوضح، قراراتك أهدى.' : 'Clearer money, calmer decisions.',
                            style: TextStyle(fontSize: 13.5, color: muted, fontWeight: FontWeight.w500),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            widget.isAr ? 'توازن واضح' : 'Clear Balance',
                            style: const TextStyle(fontSize: 11.5, color: MizanColors.emerald, fontWeight: FontWeight.w700, letterSpacing: 0.8),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
