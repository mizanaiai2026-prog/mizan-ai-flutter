import 'package:flutter/material.dart';
import '../core/services/biometric_service.dart';
import '../core/theme/mizan_theme.dart';
import '../widgets/mizan_logo.dart';

class LockScreen extends StatefulWidget {
  final String userName;
  final String expectedPin;
  final VoidCallback onUnlocked;
  final bool isAr;

  const LockScreen({
    super.key,
    required this.userName,
    required this.expectedPin,
    required this.onUnlocked,
    this.isAr = true,
  });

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
    final ok = await BiometricService.authenticate(isAr: widget.isAr);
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
    final ar = widget.isAr;
    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF061E73), MizanColors.royalBlue, Color(0xFF0B1220)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  MizanLogo(height: 32, isDark: true, isAr: ar),
                  Column(
                    children: [
                      Container(
                        width: 68,
                        height: 68,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.16),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: Colors.white.withOpacity(0.3)),
                        ),
                        child: const Icon(
                          Icons.fingerprint_rounded,
                          color: MizanColors.emeraldBright,
                          size: 36,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        ar ? 'أهلاً يا ${widget.userName}.' : 'Welcome back, ${widget.userName}.',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        ar
                            ? 'افتح التطبيق ببصمتك أو رمزك الاحتياطي.'
                            : 'Unlock with biometrics or your backup PIN.',
                        style: const TextStyle(fontSize: 12, color: Color(0xFFDBEAFE)),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton.icon(
                          onPressed: _tryBiometric,
                          icon: const Icon(Icons.fingerprint_rounded),
                          label: Text(
                            ar ? 'فتح ببصمة الجهاز' : 'Unlock with Biometrics',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: MizanColors.royalBlueDark,
                            elevation: 2,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          ),
                        ),
                      ),
                      if (widget.expectedPin.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(
                            4,
                            (i) => Container(
                              margin: const EdgeInsets.symmetric(horizontal: 7),
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: _pin.length > i
                                    ? MizanColors.emeraldBright
                                    : Colors.white24,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: GridView.count(
                            shrinkWrap: true,
                            crossAxisCount: 3,
                            childAspectRatio: 1.65,
                            physics: const NeverScrollableScrollPhysics(),
                            children: ['1', '2', '3', '4', '5', '6', '7', '8', '9', '', '0', '⌫']
                                .map((k) {
                              if (k.isEmpty) return const SizedBox.shrink();
                              return InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: () => _tapKey(k),
                                child: Center(
                                  child: Text(
                                    k,
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    ar ? 'حماية محلية مشفرة' : 'Encrypted Local Protection',
                    style: const TextStyle(fontSize: 11, color: Colors.white60),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
