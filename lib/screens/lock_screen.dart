import 'package:flutter/material.dart';
import '../core/services/biometric_service.dart';
import '../core/theme/mizan_theme.dart';
import '../widgets/mizan_logo.dart';

class LockScreen extends StatefulWidget {
  final String userName;
  final String expectedPin;
  final VoidCallback onUnlocked;

  const LockScreen({super.key, required this.userName, required this.expectedPin, required this.onUnlocked});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String _pin = '';

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 350), _tryBiometric);
  }

  Future<void> _tryBiometric() async {
    final ok = await BiometricService.authenticate(isAr: true);
    if (ok && mounted) widget.onUnlocked();
  }

  void _tapKey(String k) {
    if (k == '⌫') {
      if (_pin.isNotEmpty) setState(() => _pin = _pin.substring(0, _pin.length - 1));
      return;
    }
    if (_pin.length < 4) {
      setState(() => _pin += k);
      if (widget.expectedPin.isNotEmpty && _pin == widget.expectedPin) {
        widget.onUnlocked();
      } else if (_pin.length == 4) {
        Future.delayed(const Duration(milliseconds: 220), () {
          if (mounted) setState(() => _pin = '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: MizanColors.charcoal,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const MizanLogo(height: 28, isDark: true, isAr: true),
                Column(
                  children: [
                    Container(
                      width: 64, height: 64,
                      decoration: BoxDecoration(
                        color: MizanColors.emeraldSoft,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Icon(Icons.fingerprint_rounded, color: MizanColors.emerald, size: 34),
                    ),
                    const SizedBox(height: 18),
                    Text('أهلًا يا ${widget.userName}.', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white)),
                    const SizedBox(height: 6),
                    const Text('افتح التطبيق ببصمتك أو رمزك الاحتياطي.', style: TextStyle(fontSize: 12, color: MizanColors.mutedDark)),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: _tryBiometric,
                        icon: const Icon(Icons.fingerprint_rounded),
                        label: const Text('فتح ببصمة الجهاز', style: TextStyle(fontWeight: FontWeight.w700)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: MizanColors.emerald,
                          foregroundColor: MizanColors.charcoal,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                    ),
                    if (widget.expectedPin.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(4, (i) => Container(
                          margin: const EdgeInsets.symmetric(horizontal: 7),
                          width: 11, height: 11,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _pin.length > i ? MizanColors.emerald : Colors.white24,
                          ),
                        )),
                      ),
                      const SizedBox(height: 20),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: GridView.count(
                          shrinkWrap: true, crossAxisCount: 3, childAspectRatio: 1.65,
                          physics: const NeverScrollableScrollPhysics(),
                          children: ['1','2','3','4','5','6','7','8','9','','0','⌫'].map((k) {
                            if (k.isEmpty) return const SizedBox.shrink();
                            return InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () => _tapKey(k),
                              child: Center(child: Text(k, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: Colors.white))),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ],
                ),
                const Text('توازن واضح', style: TextStyle(fontSize: 11, color: MizanColors.mutedDark)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
