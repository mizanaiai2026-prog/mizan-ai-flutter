import 'package:flutter/material.dart';
import '../core/config/env.dart';
import '../core/models/mizan_state.dart';
import '../core/services/mizan_backend.dart';
import '../core/theme/mizan_theme.dart';
import '../widgets/mizan_badges.dart';
import '../widgets/mizan_logo.dart';
import 'finance_screens.dart';

class SimulatorScreen extends StatefulWidget {
  final bool isAr;
  final Map<String, dynamic> data;
  const SimulatorScreen({super.key, required this.isAr, required this.data});

  @override
  State<SimulatorScreen> createState() => _SimulatorScreenState();
}

class _SimulatorScreenState extends State<SimulatorScreen> {
  final _amtCtrl = TextEditingController(text: '3000');

  @override
  Widget build(BuildContext context) {
    final ar = widget.isAr;
    final safe = MizanState.safeToSpend(widget.data);
    final purchase = double.tryParse(_amtCtrl.text) ?? 0;
    final remaining = safe - purchase;
    final cur = (widget.data['settings']?['baseCurrency'] ?? 'EGP').toString();
    final isSafe = remaining >= 0;

    return SubPageShell(
      isAr: ar,
      title: ar ? 'المحاكي المالي' : 'Purchase Simulator',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(ar ? 'قبل ما تشتري، شوف الصورة كاملة.' : 'See the full picture before you buy.', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(ar ? 'سعر الحاجة اللي ناوي تشتريها' : 'Planned Purchase Amount', style: TextStyle(fontSize: 12, color: MizanColors.muted(context))),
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
                Text(isSafe ? (ar ? 'قرار آمن ✓' : 'Safe Decision ✓') : (ar ? 'هتتجاوز المتاح للصرف!' : 'Exceeds Safe-to-Spend!'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: isSafe ? MizanColors.emerald : MizanColors.danger)),
                const SizedBox(height: 8),
                Text(ar ? 'المتاح للصرف بأمان بعد الشراء:' : 'Safe-to-Spend after purchase:', style: TextStyle(fontSize: 12, color: MizanColors.muted(context))),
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

class ToolsScreen extends StatefulWidget {
  final bool isAr;
  final Map<String, dynamic> data;
  final bool isPlus;
  final VoidCallback onRequirePlus;
  const ToolsScreen({super.key, required this.isAr, required this.data, required this.isPlus, required this.onRequirePlus});

  @override
  State<ToolsScreen> createState() => _ToolsScreenState();
}

class _ToolsScreenState extends State<ToolsScreen> {
  final _itemCostCtrl = TextEditingController(text: '1500');
  final _usdCtrl = TextEditingController(text: '100');

  @override
  Widget build(BuildContext context) {
    final ar = widget.isAr;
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
      isAr: ar,
      title: ar ? 'الأدوات الذكية والزكاة' : 'Smart Tools & Zakat',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          mizanCard(
            context,
            borderColor: MizanColors.gold.withOpacity(0.45),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(ar ? 'حاسبة الزكاة (2.5%)' : 'Zakat Calculator (2.5%)', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: MizanColors.gold)),
                    if (!widget.isPlus)
                      GestureDetector(
                        onTap: widget.onRequirePlus,
                        child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: MizanColors.gold, borderRadius: BorderRadius.circular(8)), child: const Text('PLUS', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: MizanColors.charcoal))),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text('${ar ? 'نصاب الزكاة (85 جم ذهب 24)' : 'Nisab (85g Gold 24K)'}: ${nisab.toStringAsFixed(0)} EGP', style: TextStyle(fontSize: 12, color: MizanColors.muted(context))),
                const Divider(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(ar ? 'الزكاة التقديرية (2.5%):' : 'Estimated Zakat (2.5%):', style: const TextStyle(fontSize: 13)),
                    Text(widget.isPlus ? '${zakatDue.toStringAsFixed(0)} $cur' : (ar ? 'للمشتركين في Plus' : 'Plus Only'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: MizanColors.emerald)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(ar ? 'كم ساعة شغل يساوي هذا المبلغ؟' : 'How many work hours is this worth?', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                TextField(controller: _itemCostCtrl, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: ar ? 'سعر المنتج ($cur)' : 'Item Price ($cur)')),
                const SizedBox(height: 10),
                Text(ar ? 'يساوي تقريباً ${neededHours.toStringAsFixed(1)} ساعة عمل من وقتك.' : 'Equals ~${neededHours.toStringAsFixed(1)} hours of your work.', style: const TextStyle(fontSize: 13, color: MizanColors.emerald, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(ar ? 'محول الدولار السريع' : 'Quick USD Converter', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                TextField(controller: _usdCtrl, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: ar ? 'المبلغ بالدولار (USD)' : 'Amount in USD')),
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

class PlusScreen extends StatefulWidget {
  final bool isAr;
  final Map<String, dynamic> globalSettings;
  final VoidCallback onUpgraded;
  const PlusScreen({super.key, required this.isAr, required this.globalSettings, required this.onUpgraded});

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
    final ar = widget.isAr;
    final monthly = widget.globalSettings['plus_monthly_price'] ?? 99;
    final yearly = widget.globalSettings['plus_yearly_price'] ?? 899;
    final lifetime = widget.globalSettings['plus_lifetime_price'] ?? 2499;
    final selectedPrice = _cycle == 'lifetime' ? lifetime : _cycle == 'yearly' ? yearly : monthly;

    return SubPageShell(
      isAr: ar,
      title: 'Mizan Plus',
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Center(child: MizanLogo(height: 30, isAr: ar)),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: MizanColors.goldBg, borderRadius: BorderRadius.circular(22), border: Border.all(color: MizanColors.gold.withOpacity(0.45))),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('MIZAN PLUS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: MizanColors.gold, letterSpacing: 1.2)),
                const SizedBox(height: 6),
                Text(ar ? 'مساحة أكبر لفهم فلوسك.' : 'More clarity for your money.', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white)),
                const SizedBox(height: 10),
                Text(
                  ar
                      ? '• بدون إعلانات نهائياً\n• المستشار المالي الذكي AI غير محدود\n• التسجيل بالصوت ومسح الفواتير (OCR)\n• تصدير كشف حساب PDF احترافي\n• محفظة الذهب وتوقّع آخر الشهر'
                      : '• 100% Ad-free experience\n• Unlimited AI Financial Advisor\n• Voice Entry & Receipt OCR\n• Pro PDF Financial Statements\n• Gold Portfolio & Cashflow Forecast',
                  style: const TextStyle(fontSize: 12.5, height: 1.7, color: Colors.white70),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _planTile('yearly', ar ? 'الباقة السنوية (الأكثر توفيراً)' : 'Yearly Plan (Best Value)', '$yearly EGP / ${ar ? 'سنة' : 'yr'}'),
          const SizedBox(height: 8),
          _planTile('monthly', ar ? 'الباقة الشهرية' : 'Monthly Plan', '$monthly EGP / ${ar ? 'شهر' : 'mo'}'),
          const SizedBox(height: 8),
          _planTile('lifetime', ar ? 'مدى الحياة VIP' : 'Lifetime VIP', '$lifetime EGP'),
          const SizedBox(height: 16),
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(ar ? 'طلب تفعيل الباقة (إنستاباي / فودافون كاش)' : 'Submit Payment Request (InstaPay / Wallet)', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                TextField(controller: _refCtrl, decoration: InputDecoration(hintText: ar ? 'رقم العملية أو رقم الهاتف المحوّل منه' : 'Transaction Reference or Phone')),
                const SizedBox(height: 10),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal, minimumSize: const Size.fromHeight(46)),
                  onPressed: _busy ? null : () async {
                    if (_refCtrl.text.trim().isEmpty) return;
                    setState(() => _busy = true);
                    final res = await MizanBackend.submitPaymentRequest(cycle: _cycle, amount: selectedPrice, reference: _refCtrl.text.trim());
                    if (mounted) setState(() { _msg = res; _busy = false; _refCtrl.clear(); });
                  },
                  child: Text(ar ? 'إرسال طلب التفعيل ($selectedPrice EGP)' : 'Submit Request ($selectedPrice EGP)', style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(ar ? 'عندك كود تفعيل أو خصم؟' : 'Have a Promo Code?', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                TextField(controller: _codeCtrl, decoration: const InputDecoration(hintText: 'MIZAN-XXXX')),
                const SizedBox(height: 10),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: MizanColors.gold, foregroundColor: MizanColors.charcoal, minimumSize: const Size.fromHeight(46)),
                  onPressed: () async {
                    if (_codeCtrl.text.trim().isEmpty) return;
                    final res = await MizanBackend.redeemPromo(_codeCtrl.text);
                    if (mounted) { setState(() => _msg = res); widget.onUpgraded(); }
                  },
                  child: Text(ar ? 'تفعيل الكود الآن' : 'Redeem Code', style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
          if (_msg != null) ...[const SizedBox(height: 12), Text(_msg!, textAlign: TextAlign.center, style: const TextStyle(color: MizanColors.emerald, fontWeight: FontWeight.w600))],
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
            Row(children: [Icon(active ? Icons.radio_button_checked : Icons.radio_button_off, color: active ? MizanColors.gold : MizanColors.muted(context), size: 20), const SizedBox(width: 10), Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))]),
            Text(price, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: MizanColors.gold)),
          ],
        ),
      ),
    );
  }
}

class WrappedScreen extends StatelessWidget {
  final bool isAr;
  final Map<String, dynamic> data;
  const WrappedScreen({super.key, required this.isAr, required this.data});

  @override
  Widget build(BuildContext context) {
    final ar = isAr;
    final cur = (data['settings']?['baseCurrency'] ?? 'EGP').toString();
    final inc = MizanState.monthlyIncomeActual(data);
    final exp = MizanState.monthlyExpenses(data);
    final score = MizanState.balanceScore(data);
    final streak = MizanState.calculateStreak(data);
    final ym = DateTime.now().toIso8601String().substring(0, 7);
    final noSpendCount = ((data['noSpendDays'] as List?) ?? []).where((d) => '$d'.startsWith(ym)).length;

    return SubPageShell(
      isAr: ar,
      title: ar ? 'ملخص الشهر (Wrapped)' : 'Monthly Wrapped',
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(gradient: const LinearGradient(colors: [MizanColors.heroTop, MizanColors.heroBottom]), borderRadius: BorderRadius.circular(24), border: Border.all(color: MizanColors.emerald.withOpacity(0.4))),
            child: Column(
              children: [
                Text(ar ? 'مؤشر التوازن المالي' : 'Financial Balance Score', style: const TextStyle(fontSize: 12, color: MizanColors.mutedDark)),
                const SizedBox(height: 8),
                Text('$score / 100', style: const TextStyle(fontSize: 42, fontWeight: FontWeight.w700, color: MizanColors.emerald)),
                const Divider(height: 30, color: Colors.white12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Column(children: [Text(ar ? 'إجمالي الدخل' : 'Total Income', style: const TextStyle(fontSize: 11, color: MizanColors.mutedDark)), Text('${inc.toStringAsFixed(0)} $cur', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: MizanColors.emerald))]),
                    Column(children: [Text(ar ? 'إجمالي المصاريف' : 'Total Spent', style: const TextStyle(fontSize: 11, color: MizanColors.mutedDark)), Text('${exp.toStringAsFixed(0)} $cur', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white))]),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: mizanCard(context, borderColor: MizanColors.gold.withOpacity(0.45), child: Column(children: [const Text('🔥', style: TextStyle(fontSize: 26)), const SizedBox(height: 6), Text('$streak ${ar ? 'أيام' : 'days'}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: MizanColors.gold)), Text(ar ? 'سلسلة الالتزام اليومي' : 'Daily Streak', textAlign: TextAlign.center, style: TextStyle(fontSize: 10.5, color: MizanColors.muted(context)))]))),
              const SizedBox(width: 10),
              Expanded(child: mizanCard(context, borderColor: MizanColors.emerald.withOpacity(0.45), child: Column(children: [const Text('🏆', style: TextStyle(fontSize: 26)), const SizedBox(height: 6), Text('$noSpendCount ${ar ? 'أيام' : 'days'}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: MizanColors.emerald)), Text(ar ? 'أيام بدون صرف' : 'No-Spend Days', textAlign: TextAlign.center, style: TextStyle(fontSize: 10.5, color: MizanColors.muted(context)))]))),
            ],
          ),
        ],
      ),
    );
  }
}

class AboutLegalScreen extends StatelessWidget {
  final bool isAr;
  final Map<String, dynamic> globalSettings;
  const AboutLegalScreen({super.key, required this.isAr, required this.globalSettings});

  @override
  Widget build(BuildContext context) {
    final ar = isAr;
    final support = (globalSettings['support_contact'] ?? 'support@mizan-ai.app').toString();
    final customPolicy = globalSettings['privacy_policy_text']?.toString();
    final policyText = (customPolicy != null && customPolicy.trim().isNotEmpty) ? customPolicy : MizanState.defaultPrivacyPolicy(ar);

    return SubPageShell(
      isAr: ar,
      title: ar ? 'عن ميزان AI وسياسة الخصوصية' : 'About & Privacy Policy',
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(child: MizanLogo(height: 32, isAr: ar)),
          const SizedBox(height: 10),
          Center(child: Text('${ar ? 'الإصدار' : 'Version'} ${EnvConfig.appVersion}', style: TextStyle(fontSize: 12, color: MizanColors.muted(context)))),
          const SizedBox(height: 18),
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(policyText, style: const TextStyle(fontSize: 12.5, height: 1.7)),
                const Divider(height: 24),
                Text('${ar ? 'التواصل والدعم' : 'Support'}: $support', style: const TextStyle(fontSize: 12, color: MizanColors.emerald, fontWeight: FontWeight.w600)),
                if ((globalSettings['support_whatsapp'] ?? '').toString().trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text('${ar ? 'واتساب الدعم' : 'WhatsApp Support'}: ${globalSettings['support_whatsapp']}', style: const TextStyle(fontSize: 12, color: MizanColors.emerald, fontWeight: FontWeight.w600)),
                ],
                if ((globalSettings['privacy_policy_url'] ?? '').toString().trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  SelectableText('${ar ? 'رابط سياسة الخصوصية' : 'Privacy Policy URL'}: ${globalSettings['privacy_policy_url']}', style: const TextStyle(fontSize: 11, color: MizanColors.royalBlue)),
                ],
                if ((globalSettings['terms_url'] ?? '').toString().trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  SelectableText('${ar ? 'رابط الشروط والأحكام' : 'Terms URL'}: ${globalSettings['terms_url']}', style: const TextStyle(fontSize: 11, color: MizanColors.royalBlue)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
