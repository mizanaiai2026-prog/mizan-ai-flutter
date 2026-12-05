import 'package:flutter/material.dart';
import '../core/models/mizan_state.dart';
import '../core/services/mizan_backend.dart';
import '../core/theme/mizan_theme.dart';
import '../widgets/mizan_logo.dart';

class ConsentGateScreen extends StatefulWidget {
  final bool isAr;
  final String? customPolicyText;
  final int policyVersion;
  final bool isUpdate;
  final VoidCallback onAccepted;

  const ConsentGateScreen({
    super.key,
    required this.isAr,
    this.customPolicyText,
    this.policyVersion = 1,
    this.isUpdate = false,
    required this.onAccepted,
  });

  @override
  State<ConsentGateScreen> createState() => _ConsentGateScreenState();
}

class _ConsentGateScreenState extends State<ConsentGateScreen> {
  bool _checked = false;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final ar = widget.isAr;
    final policyText = (widget.customPolicyText != null && widget.customPolicyText!.trim().isNotEmpty)
        ? widget.customPolicyText!
        : MizanState.defaultPrivacyPolicy(ar);

    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: MizanLogo(height: 28, isAr: ar)),
                const SizedBox(height: 16),
                Text(
                  widget.isUpdate
                      ? (ar ? 'تم تحديث سياسة الخصوصية' : 'Privacy Policy Updated')
                      : (ar ? 'قبل ما نبدأ، خلّينا على وضوح.' : 'Before we begin, full clarity.'),
                  style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  widget.isUpdate
                      ? (ar ? 'قامت الإدارة بتحديث سياسة الخصوصية. يرجى قراءتها والموافقة للمتابعة.' : 'Administration has updated the Privacy Policy. Please review and accept to continue.')
                      : (ar ? 'اقرأ سياسة الخصوصية الكاملة وأكّد موافقتك للمتابعة.' : 'Read the full Privacy Policy and confirm your agreement.'),
                  style: TextStyle(fontSize: 12, color: MizanColors.muted(context)),
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: MizanColors.surface(context),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: MizanColors.border(context)),
                    ),
                    child: SingleChildScrollView(
                      child: Text(policyText, style: const TextStyle(fontSize: 12.5, height: 1.7)),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _checked,
                  onChanged: (v) => setState(() => _checked = v == true),
                  activeColor: MizanColors.emerald,
                  title: Text(
                    ar ? 'أقرّ بأنني قرأت سياسة الخصوصية وشروط الاستخدام وأوافق عليها.' : 'I have read and agree to the Privacy Policy & Terms of Use.',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 50,
                  child: ElevatedButton(
                    onPressed: (!_checked || _busy) ? null : () async {
                      setState(() => _busy = true);
                      await MizanBackend.acceptTerms(policyVersion: widget.policyVersion);
                      widget.onAccepted();
                    },
                    style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                    child: Text(_busy ? '...' : (ar ? 'أوافق وأتابع' : 'Accept & Continue'), style: const TextStyle(fontWeight: FontWeight.w700)),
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
  final bool isAr;
  final Map<String, dynamic> data;
  final Future<void> Function(Map<String, dynamic>) onComplete;
  const OnboardingScreen({super.key, required this.isAr, required this.data, required this.onComplete});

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
    final ar = widget.isAr;
    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  MizanLogo(height: 26, isAr: ar),
                  TextButton(onPressed: () => _finish(skip: true), child: Text(ar ? 'تخطي' : 'Skip', style: TextStyle(color: MizanColors.muted(context)))),
                ],
              ),
              const SizedBox(height: 24),
              Text(ar ? 'خلّينا نضبط ميزانك في 30 ثانية.' : 'Set up your balance in 30 seconds.', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(ar ? 'الأرقام دي بتساعدنا نحسبلك «المتاح للصرف بأمان» بدقة.' : 'These numbers help calculate your Safe-to-Spend balance accurately.', style: TextStyle(fontSize: 13, color: MizanColors.muted(context))),
              const SizedBox(height: 24),
              DropdownButtonFormField<String>(
                value: _currency,
                items: const ['EGP', 'SAR', 'AED', 'USD', 'KWD', 'QAR'].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                onChanged: (v) => setState(() => _currency = v ?? 'EGP'),
                decoration: InputDecoration(labelText: ar ? 'العملة الأساسية' : 'Base Currency'),
              ),
              const SizedBox(height: 14),
              TextField(controller: _balCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: ar ? 'رصيدك الحالي المتاح' : 'Current Available Balance')),
              const SizedBox(height: 14),
              TextField(controller: _incCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: ar ? 'دخلك أو مرتبك الشهري' : 'Monthly Income / Salary')),
              const SizedBox(height: 14),
              TextField(controller: _savCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: ar ? 'مبلغ الادخار الشهري المستهدف' : 'Monthly Savings Target')),
              const SizedBox(height: 28),
              SizedBox(
                height: 52,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  onPressed: () => _finish(skip: false),
                  child: Text(ar ? 'ابدأ رحلة الوضوح' : 'Start with Clarity', style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
