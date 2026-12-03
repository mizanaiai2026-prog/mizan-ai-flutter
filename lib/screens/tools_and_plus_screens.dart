import 'package:flutter/material.dart';
import '../core/config/env.dart';
import '../core/models/mizan_state.dart';
import '../core/services/mizan_backend.dart';
import '../core/theme/mizan_theme.dart';
import '../widgets/mizan_badges.dart';
import '../widgets/mizan_logo.dart';
import 'finance_screens.dart';

/// 1. SIMULATOR
class SimulatorScreen extends StatefulWidget {
  final Map<String, dynamic> data;
  const SimulatorScreen({super.key, required this.data});

  @override
  State<SimulatorScreen> createState() => _SimulatorScreenState();
}

class _SimulatorScreenState extends State<SimulatorScreen> {
  final _amtCtrl = TextEditingController(text: '3000');

  @override
  Widget build(BuildContext context) {
    final safe = MizanState.safeToSpend(widget.data);
    final purchase = double.tryParse(_amtCtrl.text) ?? 0;
    final remaining = safe - purchase;
    final cur = (widget.data['settings']?['baseCurrency'] ?? 'EGP').toString();
    final isSafe = remaining >= 0;

    return SubPageShell(
      title: 'المحاكي المالي',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('قبل ما تشتري، شوف الصورة كاملة.', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('سعر الحاجة اللي ناوي تشتريها', style: TextStyle(fontSize: 12, color: MizanColors.mutedDark)),
                const SizedBox(height: 8),
                TextField(controller: _amtCtrl, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700), decoration: InputDecoration(suffixText: cur)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          mizanCard(
            context,
            borderColor: (isSafe ? MizanColors.emerald : MizanColors.danger).withOpacity(0.5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(isSafe ? 'قرار آمن ✓' : 'هتتجاوز المتاح للصرف!', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: isSafe ? MizanColors.emerald : MizanColors.danger)),
                const SizedBox(height: 8),
                const Text('المتاح للصرف بأمان بعد الشراء:', style: TextStyle(fontSize: 12, color: MizanColors.mutedDark)),
                const SizedBox(height: 4),
                Directionality(textDirection: TextDirection.ltr, child: Text('${remaining.toStringAsFixed(2)} $cur', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: isSafe ? MizanColors.emerald : MizanColors.danger))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 2. TOOLS: ZAKAT (PLUS GATE) + WORK HOURS CALCULATOR + CURRENCY CONVERTER
class ToolsScreen extends StatefulWidget {
  final Map<String, dynamic> data;
  final bool isPlus;
  final VoidCallback onRequirePlus;
  const ToolsScreen({super.key, required this.data, required this.isPlus, required this.onRequirePlus});

  @override
  State<ToolsScreen> createState() => _ToolsScreenState();
}

class _ToolsScreenState extends State<ToolsScreen> {
  final _itemCostCtrl = TextEditingController(text: '1500');
  final _usdCtrl = TextEditingController(text: '100');

  @override
  Widget build(BuildContext context) {
    final bal = MizanState.totalBalance(widget.data);
    final rates = Map<String, dynamic>.from(widget.data['marketRates'] ?? {});
    final gold24 = (num.tryParse('${rates['gold24Egp'] ?? 5314}') ?? 5314).toDouble();
    final usdRate = (num.tryParse('${rates['usdEgp'] ?? 50.8}') ?? 50.8).toDouble();
    final nisab = gold24 * 85;
    final zakatDue = bal * 0.025;
    final cur = (widget.data['settings']?['baseCurrency'] ?? 'EGP').toString();

    final income = (num.tryParse('${widget.data['settings']?['monthlyIncome'] ?? 16000}') ?? 16000).toDouble();
    final hoursPerMonth = (num.tryParse('${widget.data['settings']?['monthlyWorkHours'] ?? 160}') ?? 160).toDouble();
    final hourlyRate = income > 0 ? income / hoursPerMonth : 100.0;
    final itemCost = double.tryParse(_itemCostCtrl.text) ?? 0;
    final neededHours = hourlyRate > 0 ? itemCost / hourlyRate : 0;

    return SubPageShell(
      title: 'الأدوات الذكية والزكاة',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Zakat Card (Plus Gate matching Web L2247)
          mizanCard(
            context,
            borderColor: MizanColors.gold.withOpacity(0.45),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('حاسبة الزكاة (2.5%)', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: MizanColors.gold)),
                    if (!widget.isPlus)
                      GestureDetector(
                        onTap: widget.onRequirePlus,
                        child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: MizanColors.gold, borderRadius: BorderRadius.circular(8)), child: const Text('PLUS', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: MizanColors.charcoal))),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text('نصاب الزكاة (85 جم ذهب 24): ${nisab.toStringAsFixed(0)} EGP', style: const TextStyle(fontSize: 12, color: MizanColors.mutedDark)),
                const Divider(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('الزكاة التقديرية (2.5%):', style: TextStyle(fontSize: 13)),
                    Text(widget.isPlus ? '${zakatDue.toStringAsFixed(0)} $cur' : 'للمشتركين في Plus', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: MizanColors.emerald)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Work Hours Calculator
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('كم ساعة شغل يساوي هذا المبلغ؟', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                TextField(controller: _itemCostCtrl, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: 'سعر المنتج ($cur)')),
                const SizedBox(height: 10),
                Text('يساوي تقريباً ${neededHours.toStringAsFixed(1)} ساعة عمل من وقتك.', style: const TextStyle(fontSize: 13, color: MizanColors.emerald, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Currency Converter
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('محول الدولار السريع', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                TextField(controller: _usdCtrl, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'المبلغ بالدولار (USD)')),
                const SizedBox(height: 10),
                Text('= ${((double.tryParse(_usdCtrl.text) ?? 0) * usdRate).toStringAsFixed(2)} EGP', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: MizanColors.royalBlue)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 3. PLUS PAYWALL (Dynamic Prices from Admin Panel + Payment Request + Promo Code)
class PlusScreen extends StatefulWidget {
  final Map<String, dynamic> globalSettings;
  final VoidCallback onUpgraded;
  const PlusScreen({super.key, required this.globalSettings, required this.onUpgraded});

  @override
  State<PlusScreen> createState() => _PlusScreenState();
}

class _PlusScreenState extends State<PlusScreen> {
  String _cycle = 'yearly';
  final _refCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  String? _msg;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final monthly = widget.globalSettings['plus_monthly_price'] ?? 99;
    final yearly = widget.globalSettings['plus_yearly_price'] ?? 899;
    final lifetime = widget.globalSettings['plus_lifetime_price'] ?? 2499;
    final selectedPrice = _cycle == 'lifetime' ? lifetime : _cycle == 'yearly' ? yearly : monthly;

    return SubPageShell(
      title: 'Mizan Plus',
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const Center(child: MizanLogo(height: 30, isDark: true, isAr: true)),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: MizanColors.goldBg, borderRadius: BorderRadius.circular(22), border: Border.all(color: MizanColors.gold.withOpacity(0.45))),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('MIZAN PLUS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: MizanColors.gold, letterSpacing: 1.2)),
                SizedBox(height: 6),
                Text('مساحة أكبر لفهم فلوسك.', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white)),
                SizedBox(height: 10),
                Text('• بدون إعلانات نهائياً\n• المستشار المالي الذكي AI غير محدود\n• التسجيل بالصوت ومسح الفواتير (OCR)\n• تصدير كشف حساب PDF احترافي\n• حاسبة الزكاة وإضافة الاشتراكات بضغطة', style: TextStyle(fontSize: 12.5, height: 1.7, color: Colors.white70)),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Dynamic Pricing Cards from /admin
          _planTile('yearly', 'الباقة السنوية (الأكثر توفيراً)', '$yearly EGP / سنة'),
          const SizedBox(height: 8),
          _planTile('monthly', 'الباقة الشهرية', '$monthly EGP / شهر'),
          const SizedBox(height: 8),
          _planTile('lifetime', 'مدى الحياة VIP (دفعة واحدة)', '$lifetime EGP'),
          const SizedBox(height: 16),

          // Manual Payment Request (Reviewed in /admin -> Payments)
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('طلب تفعيل الباقة (إنستاباي / فودافون كاش)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                TextField(controller: _refCtrl, decoration: const InputDecoration(hintText: 'رقم العملية أو رقم الهاتف المحوّل منه')),
                const SizedBox(height: 10),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal, minimumSize: const Size.fromHeight(46)),
                  onPressed: _busy ? null : () async {
                    if (_refCtrl.text.trim().isEmpty) return;
                    setState(() => _busy = true);
                    final res = await MizanBackend.submitPaymentRequest(cycle: _cycle, amount: selectedPrice, reference: _refCtrl.text.trim());
                    if (mounted) setState(() { _msg = res; _busy = false; _refCtrl.clear(); });
                  },
                  child: Text('إرسال طلب التفعيل ($selectedPrice EGP)', style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Promo Code Redeem
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('عندك كود تفعيل أو خصم؟', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                TextField(controller: _codeCtrl, decoration: const InputDecoration(hintText: 'MIZAN-XXXX')),
                const SizedBox(height: 10),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: MizanColors.gold, foregroundColor: MizanColors.charcoal, minimumSize: const Size.fromHeight(46)),
                  onPressed: () async {
                    if (_codeCtrl.text.trim().isEmpty) return;
                    final res = await MizanBackend.redeemPromo(_codeCtrl.text);
                    if (mounted) {
                      setState(() => _msg = res);
                      widget.onUpgraded();
                    }
                  },
                  child: const Text('تفعيل الكود الآن', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
          if (_msg != null) ...[
            const SizedBox(height: 12),
            Text(_msg!, textAlign: TextAlign.center, style: const TextStyle(color: MizanColors.emerald, fontWeight: FontWeight.w600)),
          ],
        ],
      ),
    );
  }

  Widget _planTile(String key, String title, String price) {
    final active = _cycle == key;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => setState(() => _cycle = key),
      child: mizanCard(
        context,
        borderColor: active ? MizanColors.gold : null,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(children: [Icon(active ? Icons.radio_button_checked : Icons.radio_button_off, color: active ? MizanColors.gold : MizanColors.mutedDark, size: 20), const SizedBox(width: 10), Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))]),
            Text(price, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: MizanColors.gold)),
          ],
        ),
      ),
    );
  }
}

/// 4. MONTHLY WRAPPED SUMMARY (WITH STREAK & NO-SPEND DAY BADGES)
class WrappedScreen extends StatelessWidget {
  final Map<String, dynamic> data;
  const WrappedScreen({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final cur = (data['settings']?['baseCurrency'] ?? 'EGP').toString();
    final inc = MizanState.monthlyIncomeActual(data);
    final exp = MizanState.monthlyExpenses(data);
    final score = MizanState.balanceScore(data);
    final streak = MizanState.calculateStreak(data);
    final ym = DateTime.now().toIso8601String().substring(0, 7);
    final noSpendCount = ((data['noSpendDays'] as List?) ?? []).where((d) => '$d'.startsWith(ym)).length;

    return SubPageShell(
      title: 'ملخص الشهر (Wrapped)',
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [MizanColors.heroTop, MizanColors.heroBottom]),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: MizanColors.emerald.withOpacity(0.4)),
            ),
            child: Column(
              children: [
                const Text('مؤشر التوازن المالي', style: TextStyle(fontSize: 12, color: MizanColors.mutedDark)),
                const SizedBox(height: 8),
                Text('$score / 100', style: const TextStyle(fontSize: 42, fontWeight: FontWeight.w700, color: MizanColors.emerald)),
                const Divider(height: 30, color: Colors.white12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Column(children: [const Text('إجمالي الدخل', style: TextStyle(fontSize: 11, color: MizanColors.mutedDark)), Text('${inc.toStringAsFixed(0)} $cur', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: MizanColors.emerald))]),
                    Column(children: [const Text('إجمالي المصاريف', style: TextStyle(fontSize: 11, color: MizanColors.mutedDark)), Text('${exp.toStringAsFixed(0)} $cur', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white))]),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: mizanCard(
                  context,
                  borderColor: MizanColors.gold.withOpacity(0.45),
                  child: Column(
                    children: [
                      const Text('🔥', style: TextStyle(fontSize: 26)),
                      const SizedBox(height: 6),
                      Text('$streak أيام', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: MizanColors.gold)),
                      const Text('سلسلة الالتزام اليومي', textAlign: TextAlign.center, style: TextStyle(fontSize: 10.5, color: MizanColors.mutedDark)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: mizanCard(
                  context,
                  borderColor: MizanColors.emerald.withOpacity(0.45),
                  child: Column(
                    children: [
                      const Text('🏆', style: TextStyle(fontSize: 26)),
                      const SizedBox(height: 6),
                      Text('$noSpendCount أيام', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: MizanColors.emerald)),
                      const Text('أيام بدون صرف هذا الشهر', textAlign: TextAlign.center, style: TextStyle(fontSize: 10.5, color: MizanColors.mutedDark)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (noSpendCount >= 3) ...[
            const SizedBox(height: 14),
            mizanCard(
              context,
              borderColor: MizanColors.gold.withOpacity(0.6),
              child: const Row(
                children: [
                  Icon(Icons.workspace_premium_rounded, color: MizanColors.gold, size: 28),
                  SizedBox(width: 12),
                  Expanded(child: Text('شارة «بطل الادخار»! حققت 3 أيام أو أكثر بدون صرف هذا الشهر.', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 5. ABOUT & LEGAL
class AboutLegalScreen extends StatelessWidget {
  final Map<String, dynamic> globalSettings;
  const AboutLegalScreen({super.key, required this.globalSettings});

  @override
  Widget build(BuildContext context) {
    final support = (globalSettings['support_contact'] ?? 'support@mizan-ai.app').toString();
    return SubPageShell(
      title: 'عن ميزان AI والخصوصية',
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Center(child: MizanLogo(height: 32, isDark: true, isAr: true)),
          const SizedBox(height: 12),
          const Center(child: Text('الإصدار ${EnvConfig.appVersion} — تطبيق أصلي', style: TextStyle(fontSize: 12, color: MizanColors.mutedDark))),
          const SizedBox(height: 20),
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('سياسة الخصوصية والشروط', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                const Text('بياناتك المالية مشفرة ومحمية بحسابك الخاص فقط. يمكنك تصدير بياناتك أو حذف حسابك نهائياً في أي وقت من الإعدادات.', style: TextStyle(fontSize: 12.5, height: 1.6, color: MizanColors.mutedDark)),
                const Divider(height: 24),
                Text('التواصل والدعم: $support', style: const TextStyle(fontSize: 12, color: MizanColors.emerald, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
