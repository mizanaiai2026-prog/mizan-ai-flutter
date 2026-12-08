import 'package:flutter/material.dart';
import '../core/theme/mizan_theme.dart';
import 'mizan_logo.dart';

class MotionIntroScreen extends StatefulWidget {
  final bool isDark;
  final bool isAr;
  final VoidCallback onFinished;

  const MotionIntroScreen({
    super.key,
    required this.isDark,
    required this.isAr,
    required this.onFinished,
  });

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
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1450));
    _scale = Tween<double>(begin: 0.72, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: const Interval(0.0, 0.55, curve: Curves.easeOutBack)),
    );
    _fade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: const Interval(0.15, 0.7, curve: Curves.easeIn)),
    );
    _ringScale = Tween<double>(begin: 0.55, end: 1.75).animate(
      CurvedAnimation(parent: _ctrl, curve: const Interval(0.08, 0.92, curve: Curves.easeOutCubic)),
    );
    _slide = Tween<Offset>(begin: const Offset(0, 0.35), end: Offset.zero).animate(
      CurvedAnimation(parent: _ctrl, curve: const Interval(0.35, 0.85, curve: Curves.easeOutCubic)),
    );

    _ctrl.forward();
    Future.delayed(const Duration(milliseconds: 1700), () {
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
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF061E73), MizanColors.royalBlue, Color(0xFF0A2E9E)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Center(
          child: AnimatedBuilder(
            animation: _ctrl,
            builder: (_, __) => Stack(
              alignment: Alignment.center,
              children: [
                Opacity(
                  opacity: (1.0 - _ctrl.value).clamp(0.0, 0.45),
                  child: Transform.scale(
                    scale: _ringScale.value,
                    child: Container(
                      width: 175,
                      height: 175,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: MizanColors.emeraldBright, width: 2.2),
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
                        child: MizanLogo(
                          height: 48,
                          isDark: true,
                          isAr: widget.isAr,
                          withBadge: true,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    SlideTransition(
                      position: _slide,
                      child: Opacity(
                        opacity: _fade.value,
                        child: Column(
                          children: [
                            Text(
                              widget.isAr
                                  ? 'فلوسك أوضح، قراراتك أهدى.'
                                  : 'Clearer money, calmer decisions.',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.white.withOpacity(0.9),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: Colors.white.withOpacity(0.24)),
                              ),
                              child: Text(
                                widget.isAr ? 'توازن مالي ذكي · v2.0' : 'Smart Clear Balance · v2.0',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: MizanColors.emeraldBright,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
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
      ),
    );
  }
}
