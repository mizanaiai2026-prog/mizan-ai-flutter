import 'dart:async';
import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import '../core/config/env.dart';
import '../core/models/mizan_state.dart';
import '../core/services/billing_service.dart';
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
      title: ar ? 'محاكي القرارات المالية' : 'Purchase Simulator',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [MizanColors.royalBlueDark, MizanColors.royalBlue],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ar ? 'قبل ما تشتري، شوف الصورة كاملة.' : 'See the full picture before you buy.',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white),
                ),
                const SizedBox(height: 6),
                Text(
                  ar
                      ? 'المتاح للصرف بأمان حالياً: ${safe.toStringAsFixed(0)} $cur'
                      : 'Current Safe-to-Spend: ${safe.toStringAsFixed(0)} $cur',
                  style: const TextStyle(fontSize: 12, color: Color(0xFFDBEAFE)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  ar ? 'سعر المنتج أو الخدمة اللي ناوي تشتريها' : 'Planned Purchase Amount',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: MizanColors.muted(context)),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _amtCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                  decoration: InputDecoration(suffixText: cur),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          mizanCard(
            context,
            borderColor: (isSafe ? MizanColors.emerald : MizanColors.danger).withOpacity(0.55),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      isSafe ? Icons.verified_rounded : Icons.warning_amber_rounded,
                      color: isSafe ? MizanColors.emerald : MizanColors.danger,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      isSafe
                          ? (ar ? 'قرار شرائي آمن ✓' : 'Safe Purchase Decision ✓')
                          : (ar ? 'تحذير: ستتجاوز المتاح للصرف!' : 'Exceeds Safe-to-Spend!'),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: isSafe ? MizanColors.emerald : MizanColors.danger,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  ar ? 'المتاح للصرف بأمان بعد الشراء:' : 'Safe-to-Spend after purchase:',
                  style: TextStyle(fontSize: 12, color: MizanColors.muted(context)),
                ),
                const SizedBox(height: 4),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    '${remaining.toStringAsFixed(2)} $cur',
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      color: isSafe ? MizanColors.emerald : MizanColors.danger,
                    ),
                  ),
                ),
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
  const ToolsScreen({
    super.key,
    required this.isAr,
    required this.data,
    required this.isPlus,
    required this.onRequirePlus,
  });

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
    final portfolio = MizanState.portfolioSummary(widget.data);
    final zakatableWealth = bal + (portfolio['currentValue'] ?? 0);
    final rates = Map<String, dynamic>.from(widget.data['marketRates'] ?? {});
    final gold24 = (num.tryParse('${rates['gold24Egp'] ?? 5314}') ?? 5314).toDouble();
    final usdRate = (num.tryParse('${rates['usdEgp'] ?? 50.8}') ?? 50.8).toDouble();
    final nisab = gold24 * 85;
    final zakatDue = zakatableWealth * 0.025;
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
            borderColor: MizanColors.royalBlue.withOpacity(0.35),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const MizanGlossyIconTile(icon: Icons.volunteer_activism_rounded, color: MizanColors.emerald, size: 38, iconSize: 19),
                        const SizedBox(width: 10),
                        Text(
                          ar ? 'حاسبة الزكاة الشرعية (2.5%)' : 'Zakat Calculator (2.5%)',
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                    if (!widget.isPlus)
                      GestureDetector(
                        onTap: widget.onRequirePlus,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: MizanColors.gold, borderRadius: BorderRadius.circular(8)),
                          child: const Text('PLUS', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: MizanColors.charcoal)),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '${ar ? 'نصاب الزكاة اليوم (85 جم ذهب عيار 24)' : 'Current Nisab (85g Gold 24K)'}: ${nisab.toStringAsFixed(0)} EGP',
                  style: TextStyle(fontSize: 12, color: MizanColors.muted(context)),
                ),
                const Divider(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(ar ? 'مقدار الزكاة التقديري:' : 'Estimated Zakat (2.5%):', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    Text(
                      widget.isPlus ? '${zakatDue.toStringAsFixed(0)} $cur' : (ar ? 'متاح لمشتركي Plus' : 'Plus Only'),
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: MizanColors.emerald),
                    ),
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
                Text(ar ? 'حاسبة قيمة المشتريات بساعات عملك' : 'Work Hours Cost Calculator', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                TextField(
                  controller: _itemCostCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(labelText: ar ? 'سعر المنتج ($cur)' : 'Item Price ($cur)'),
                ),
                const SizedBox(height: 10),
                Text(
                  ar
                      ? 'يساوي تقريباً ${neededHours.toStringAsFixed(1)} ساعة عمل من مجهودك.'
                      : 'Equals ~${neededHours.toStringAsFixed(1)} hours of your work.',
                  style: const TextStyle(fontSize: 13, color: MizanColors.royalBlue, fontWeight: FontWeight.w700),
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
                Text(ar ? 'محول الدولار الفوري' : 'Quick USD Converter', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                TextField(
                  controller: _usdCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(labelText: ar ? 'المبلغ بالدولار (USD)' : 'Amount in USD'),
                ),
                const SizedBox(height: 10),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    '= ${((double.tryParse(_usdCtrl.text) ?? 0) * usdRate).toStringAsFixed(2)} EGP',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: MizanColors.emerald),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Automated Google Play Billing Paywall Screen (Matches Figma Screen 23)
class PlusScreen extends StatefulWidget {
  final bool isAr;
  final Map<String, dynamic> globalSettings;
  final Map<String, dynamic>? profile;
  final VoidCallback onUpgraded;

  const PlusScreen({
    super.key,
    required this.isAr,
    required this.globalSettings,
    this.profile,
    required this.onUpgraded,
  });

  @override
  State<PlusScreen> createState() => _PlusScreenState();
}

class _PlusScreenState extends State<PlusScreen> {
  String _cycle = 'yearly';
  final _codeCtrl = TextEditingController();
  bool _showPromo = false;
  String? _msg;
  bool _busy = false;
  bool _restoring = false;
  Map<String, ProductDetails> _storeProducts = {};
  StreamSubscription<List<PurchaseDetails>>? _purchaseSub;

  @override
  void initState() {
    super.initState();
    _initPlayBilling();
  }

  Future<void> _initPlayBilling() async {
    _purchaseSub = BillingService.listenToPurchaseUpdates(
      isAr: widget.isAr,
      globalSettings: widget.globalSettings,
      onUpdate: (busy, message, upgraded) {
        if (!mounted) return;
        setState(() {
          _busy = busy;
          if (message != null) _msg = message;
        });
        if (upgraded) {
          widget.onUpgraded();
        }
      },
    );

    final loaded = await BillingService.loadStoreProducts();
    if (mounted && loaded.$2.isNotEmpty) {
      setState(() => _storeProducts = loaded.$2);
    }
  }

  @override
  void dispose() {
    _purchaseSub?.cancel();
    _codeCtrl.dispose();
    super.dispose();
  }

  String _displayPrice(String cycle, num fallbackEgp) {
    final sku = BillingService.productIdForCycle(cycle);
    final storeProd = _storeProducts[sku];
    if (storeProd != null && storeProd.price.isNotEmpty) {
      return storeProd.price;
    }
    return '$fallbackEgp EGP';
  }

  @override
  Widget build(BuildContext context) {
    final ar = widget.isAr;
    final monthly = (num.tryParse('${widget.globalSettings['plus_monthly_price'] ?? 79}') ?? 79);
    final yearly = (num.tryParse('${widget.globalSettings['plus_yearly_price'] ?? 599}') ?? 599);
    final lifetime = (num.tryParse('${widget.globalSettings['plus_lifetime_price'] ?? 1499}') ?? 1499);

    final selectedDisplayPrice = _cycle == 'lifetime'
        ? _displayPrice('lifetime', lifetime)
        : _cycle == 'yearly'
            ? _displayPrice('yearly', yearly)
            : _displayPrice('monthly', monthly);

    return SubPageShell(
      isAr: ar,
      title: ar ? 'ترقية إلى Mizan Plus' : 'Upgrade to Mizan Plus',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
        children: [
          // Royal-Blue & Gold Luxury Hero Header
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF061E73), MizanColors.royalBlue, Color(0xFF0F35B8)],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: MizanColors.royalBlue.withOpacity(0.28),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const MizanLogo(height: 30, isDark: true, withBadge: true),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: MizanColors.gold.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: MizanColors.gold.withOpacity(0.55)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.workspace_premium_rounded, size: 14, color: MizanColors.gold),
                          SizedBox(width: 4),
                          Text(
                            'MIZAN PLUS',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: MizanColors.gold),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  ar ? 'وضوح مالي كامل، بدون حدود.' : 'Complete financial clarity, unlocked.',
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white),
                ),
                const SizedBox(height: 12),
                ...[
                  ar ? 'بدون أي إعلانات نهائياً في جميع الشاشات' : '100% Ad-free across all screens',
                  ar ? 'المستشار المالي الذكي AI وتوقعات نهاية الشهر' : 'Unlimited AI Advisor & Cashflow Forecast',
                  ar ? 'تسجيل المعاملات بالصوت ومسح الفواتير بالكاميرا OCR' : 'Voice Entry & Camera Receipt OCR',
                  ar ? 'تصدير ومعاينة التقرير الشهري وكشف الحساب A4 PDF' : '2-Page A4 Executive PDF Report & Preview',
                  ar ? 'محفظة الذهب والعملات وحاسبة الزكاة الشرعية' : 'Gold & FX Portfolio + Zakat Calculator',
                ].map(
                  (feat) => Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Row(
                      children: [
                        const Icon(Icons.check_circle_rounded, size: 17, color: MizanColors.emeraldBright),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            feat,
                            style: const TextStyle(fontSize: 12.2, color: Colors.white, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // 3 Automated Google Play Tier Cards
          _planCard(
            keyName: 'yearly',
            badge: ar ? 'الأكثر توفيراً · وفر 37%' : 'BEST VALUE · SAVE 37%',
            title: ar ? 'الباقة السنوية' : 'Yearly Plan',
            subtitle: ar ? 'تتجدد سنوياً عبر Google Play — إلغاء في أي وقت' : 'Billed annually via Google Play — cancel anytime',
            priceText: _displayPrice('yearly', yearly),
            periodText: ar ? '/ سنة' : '/ yr',
          ),
          const SizedBox(height: 10),
          _planCard(
            keyName: 'monthly',
            title: ar ? 'الباقة الشهرية' : 'Monthly Plan',
            subtitle: ar ? 'مرونة شهرية كاملة عبر Google Play' : 'Flexible monthly billing via Google Play',
            priceText: _displayPrice('monthly', monthly),
            periodText: ar ? '/ شهر' : '/ mo',
          ),
          const SizedBox(height: 10),
          _planCard(
            keyName: 'lifetime',
            badge: ar ? 'دفعة واحدة مدى الحياة' : 'ONE-TIME UNLOCK',
            title: ar ? 'باقة VIP مدى الحياة' : 'Lifetime VIP',
            subtitle: ar ? 'ادفع مرة واحدة فقط واستمتع بـ Plus للأبد' : 'Pay once via Google Play, own Plus forever',
            priceText: _displayPrice('lifetime', lifetime),
            periodText: '',
          ),
          const SizedBox(height: 18),

          // Automated Google Play Billing Green CTA Button
          SizedBox(
            height: 56,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: MizanColors.playGreen,
                foregroundColor: Colors.white,
                elevation: 4,
                shadowColor: MizanColors.playGreen.withOpacity(0.35),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              ),
              icon: _busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.3, color: Colors.white),
                    )
                  : const Icon(Icons.shop_two_rounded, size: 22),
              label: Text(
                _busy
                    ? (ar ? 'جارٍ الاتصال بـ Google Play...' : 'Connecting to Google Play...')
                    : (ar
                        ? 'اشترك تلقائياً عبر Google Play ($selectedDisplayPrice)'
                        : 'Subscribe via Google Play ($selectedDisplayPrice)'),
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
              ),
              onPressed: _busy
                  ? null
                  : () async {
                      setState(() {
                        _busy = true;
                        _msg = null;
                      });
                      final res = await BillingService.startPurchase(
                        cycle: _cycle,
                        products: _storeProducts,
                        isAr: ar,
                      );
                      if (!res.$1 && mounted) {
                        setState(() {
                          _busy = false;
                          _msg = res.$2;
                        });
                      }
                    },
            ),
          ),
          const SizedBox(height: 10),

          // Security & Restore Purchases Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.verified_user_outlined, size: 15, color: MizanColors.playGreen),
                  const SizedBox(width: 5),
                  Text(
                    ar ? 'دفع رسمي مشفر عبر متجر جوجل بلاي' : 'Secured by Google Play Billing',
                    style: TextStyle(fontSize: 11, color: MizanColors.muted(context), fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              TextButton.icon(
                onPressed: _restoring
                    ? null
                    : () async {
                        setState(() => _restoring = true);
                        final msg = await BillingService.restorePurchases(
                          currentProfile: widget.profile,
                          isAr: ar,
                        );
                        widget.onUpgraded();
                        if (mounted) {
                          setState(() {
                            _restoring = false;
                            _msg = msg;
                          });
                        }
                      },
                icon: const Icon(Icons.restore_rounded, size: 16),
                label: Text(
                  _restoring ? '...' : (ar ? 'استعادة المشتريات' : 'Restore Purchases'),
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),

          if (_msg != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: MizanColors.royalBlue.withOpacity(0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: MizanColors.royalBlue.withOpacity(0.3)),
              ),
              child: Text(
                _msg!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: MizanColors.royalBlue),
              ),
            ),
          ],

          const SizedBox(height: 12),
          // Collapsible Promo Code Card
          mizanCard(
            context,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InkWell(
                  onTap: () => setState(() => _showPromo = !_showPromo),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.confirmation_number_outlined, size: 18, color: MizanColors.royalBlue),
                          const SizedBox(width: 8),
                          Text(
                            ar ? 'هل لديك كود هدية أو تفعيل؟' : 'Have a gift or promo code?',
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                      Icon(_showPromo ? Icons.expand_less_rounded : Icons.expand_more_rounded),
                    ],
                  ),
                ),
                if (_showPromo) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _codeCtrl,
                          decoration: const InputDecoration(hintText: 'MIZAN-XXXX'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: MizanColors.royalBlue,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(92, 48),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () async {
                          if (_codeCtrl.text.trim().isEmpty) return;
                          final res = await MizanBackend.redeemPromo(_codeCtrl.text);
                          if (mounted) {
                            setState(() => _msg = res);
                            widget.onUpgraded();
                          }
                        },
                        child: Text(ar ? 'تفعيل' : 'Redeem', style: const TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _planCard({
    required String keyName,
    required String title,
    required String subtitle,
    required String priceText,
    required String periodText,
    String? badge,
  }) {
    final active = _cycle == keyName;
    return GestureDetector(
      onTap: () => setState(() => _cycle = keyName),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: active
              ? MizanColors.royalBlue.withOpacity(0.08)
              : MizanColors.surface(context),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: active ? MizanColors.royalBlue : MizanColors.border(context),
            width: active ? 2.0 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (badge != null) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: active ? MizanColors.royalBlue : MizanColors.emerald.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: active ? Colors.white : MizanColors.emerald,
                  ),
                ),
              ),
            ],
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Icon(
                        active ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                        color: active ? MizanColors.royalBlue : MizanColors.muted(context),
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 2),
                            Text(subtitle, style: TextStyle(fontSize: 11, color: MizanColors.muted(context))),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        priceText,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: active ? MizanColors.royalBlue : MizanColors.fg(context),
                        ),
                      ),
                    ),
                    if (periodText.isNotEmpty)
                      Text(periodText, style: TextStyle(fontSize: 10.5, color: MizanColors.muted(context))),
                  ],
                ),
              ],
            ),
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
      title: ar ? 'ملخص الشهر (Monthly Wrapped)' : 'Monthly Wrapped',
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(26),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF061E73), MizanColors.royalBlue, Color(0xFF0B1220)],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(28),
            ),
            child: Column(
              children: [
                Text(
                  ar ? 'مؤشر التوازن المالي الشهري' : 'Monthly Financial Balance Score',
                  style: const TextStyle(fontSize: 12, color: Color(0xFFDBEAFE), fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 10),
                Text(
                  '$score / 100',
                  style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w800, color: MizanColors.emeraldBright),
                ),
                const Divider(height: 30, color: Colors.white24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Column(
                      children: [
                        Text(ar ? 'إجمالي الدخل' : 'Total Income', style: const TextStyle(fontSize: 11, color: Colors.white70)),
                        const SizedBox(height: 4),
                        Text('${inc.toStringAsFixed(0)} $cur', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: MizanColors.emeraldBright)),
                      ],
                    ),
                    Column(
                      children: [
                        Text(ar ? 'إجمالي المصاريف' : 'Total Spent', style: const TextStyle(fontSize: 11, color: Colors.white70)),
                        const SizedBox(height: 4),
                        Text('${exp.toStringAsFixed(0)} $cur', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.white)),
                      ],
                    ),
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
                  child: Column(
                    children: [
                      const Text('🔥', style: TextStyle(fontSize: 28)),
                      const SizedBox(height: 6),
                      Text('$streak ${ar ? 'أيام' : 'days'}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: MizanColors.royalBlue)),
                      Text(ar ? 'سلسلة الالتزام اليومي' : 'Daily Streak', textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: MizanColors.muted(context))),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: mizanCard(
                  context,
                  child: Column(
                    children: [
                      const Text('🏆', style: TextStyle(fontSize: 28)),
                      const SizedBox(height: 6),
                      Text('$noSpendCount ${ar ? 'أيام' : 'days'}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: MizanColors.emerald)),
                      Text(ar ? 'أيام بدون صرف' : 'No-Spend Days', textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: MizanColors.muted(context))),
                    ],
                  ),
                ),
              ),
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
    final policyText = (customPolicy != null && customPolicy.trim().isNotEmpty)
        ? customPolicy
        : MizanState.defaultPrivacyPolicy(ar);

    return SubPageShell(
      isAr: ar,
      title: ar ? 'عن ميزان AI وسياسة الخصوصية' : 'About & Privacy Policy',
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(child: MizanLogo(height: 36, isAr: ar)),
          const SizedBox(height: 10),
          Center(
            child: Text(
              '${ar ? 'الإصدار' : 'Version'} ${EnvConfig.appVersion} (Redesign 2.0)',
              style: TextStyle(fontSize: 12, color: MizanColors.muted(context), fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 18),
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(policyText, style: const TextStyle(fontSize: 12.5, height: 1.75)),
                const Divider(height: 26),
                Text('${ar ? 'التواصل والدعم' : 'Support'}: $support', style: const TextStyle(fontSize: 12, color: MizanColors.royalBlue, fontWeight: FontWeight.w700)),
                if ((globalSettings['support_whatsapp'] ?? '').toString().trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text('${ar ? 'واتساب الدعم' : 'WhatsApp Support'}: ${globalSettings['support_whatsapp']}', style: const TextStyle(fontSize: 12, color: MizanColors.emerald, fontWeight: FontWeight.w700)),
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
