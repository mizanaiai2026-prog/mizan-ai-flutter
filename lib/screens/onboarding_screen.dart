import 'package:flutter/material.dart';
import '../core/services/mizan_backend.dart';
import '../core/theme/mizan_theme.dart';
import '../widgets/mizan_logo.dart';

class ConsentGateScreen extends StatefulWidget {
  final VoidCallback onAccepted;
  const ConsentGateScreen({super.key, required this.onAccepted});

  @override
  State<ConsentGateScreen> createState() => _ConsentGateScreenState();
}

class _ConsentGateScreenState extends State<ConsentGateScreen> {
  bool _checked = false;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: MizanColors.charcoal,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: MizanLogo(height: 30, isDark: true, isAr: true)),
                const SizedBox(height: 28),
                const Text('قبل ما نبدأ، خلّينا على وضوح.', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: Colors.white)),
                const SizedBox(height: 8),
                const Text('في ميزان AI بياناتك المالية ملكك لوحدك، ومحمية بتشفير كامل ومش بنشاركها مع أي طرف ثالث.', style: TextStyle(fontSize: 13, height: 1.6, color: MizanColors.mutedDark)),
                const SizedBox(height: 24),
                CheckboxListTile(
                  value: _checked,
                  onChanged: (v) => setState(() => _checked = v == true),
                  activeColor: MizanColors.emerald,
                  title: const Text('أوافق على شروط الاستخدام وسياسة الخصوصية لتطبيق ميزان AI.', style: TextStyle(fontSize: 13, color: Colors.white)),
                ),
                const Spacer(),
                SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: (!_checked || _busy) ? null : () async {
                      setState(() => _busy = true);
                      await MizanBackend.acceptTerms();
                      widget.onAccepted();
                    },
                    style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                    child: Text(_busy ? '...' : 'موافق — ابدأ الآن', style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class OnboardingScreen extends StatefulWidget {
  final Map<String, dynamic> data;
  final Future<void> Function(Map<String, dynamic>) onComplete;
  const OnboardingScreen({super.key, required this.data, required this.onComplete});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _balCtrl = TextEditingController();
  final _incCtrl = TextEditingController();
  final _savCtrl = TextEditingController();
  String _currency = 'EGP';

  Future<void> _finish({bool skip = false}) async {
    final next = Map<String, dynamic>.from(widget.data);
    final wallets = List<Map<String, dynamic>>.from(next['wallets'] ?? []);
    if (!skip && wallets.isNotEmpty) {
      wallets.first['balance'] = double.tryParse(_balCtrl.text) ?? 0.0;
      wallets.first['currency'] = _currency;
    }
    final s = Map<String, dynamic>.from(next['settings'] ?? {});
    s['baseCurrency'] = _currency;
    s['monthlyIncome'] = skip ? 0.0 : (double.tryParse(_incCtrl.text) ?? 0.0);
    s['monthlySavingsGoal'] = skip ? 0.0 : (double.tryParse(_savCtrl.text) ?? 0.0);
    s['onboardingCompleted'] = true;
    next['wallets'] = wallets;
    next['settings'] = s;
    await widget.onComplete(next);
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: MizanColors.charcoal,
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const MizanLogo(height: 26, isDark: true, isAr: true),
                  TextButton(onPressed: () => _finish(skip: true), child: const Text('تخطي', style: TextStyle(color: MizanColors.mutedDark))),
                ],
              ),
              const SizedBox(height: 24),
              const Text('خلّينا نضبط ميزانك في 30 ثانية.', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: Colors.white)),
              const SizedBox(height: 6),
              const Text('الأرقام دي بتساعدنا نحسبلك «المتاح للصرف بأمان» بدقة.', style: TextStyle(fontSize: 13, color: MizanColors.mutedDark)),
              const SizedBox(height: 24),
              DropdownButtonFormField<String>(
                value: _currency,
                items: const ['EGP', 'SAR', 'AED', 'USD', 'KWD', 'QAR'].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                onChanged: (v) => setState(() => _currency = v ?? 'EGP'),
                decoration: const InputDecoration(labelText: 'العملة الأساسية'),
              ),
              const SizedBox(height: 14),
              TextField(controller: _balCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'رصيدك الحالي المتاح (كاش/بنك)')),
              const SizedBox(height: 14),
              TextField(controller: _incCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'دخلك أو مرتبك الشهري')),
              const SizedBox(height: 14),
              TextField(controller: _savCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'مبلغ الادخار الشهري المستهدف')),
              const SizedBox(height: 28),
              SizedBox(
                height: 52,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  onPressed: () => _finish(skip: false),
                  child: const Text('ابدأ رحلة الوضوح', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
