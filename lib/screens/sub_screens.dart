import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/models/mizan_state.dart';
import '../core/services/biometric_service.dart';
import '../core/services/mizan_backend.dart';
import '../core/theme/mizan_theme.dart';
import '../widgets/mizan_badges.dart';
import '../widgets/mizan_logo.dart';

class SubScreenWrapper extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;
  final bool isAr;
  const SubScreenWrapper({super.key, required this.title, this.subtitle, required this.child, this.isAr = true});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          centerTitle: true,
          backgroundColor: Colors.transparent,
          elevation: 0,
        ),
        body: child,
      ),
    );
  }
}

Widget _mizanCard(BuildContext context, {required Widget child, EdgeInsets? padding, Color? borderColor}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return Container(
    padding: padding ?? const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: isDark ? MizanColors.darkSurface : MizanColors.lightSurface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: borderColor ?? (isDark ? MizanColors.darkBorder : MizanColors.lightBorder)),
    ),
    child: child,
  );
}

/// 1. Wallets & Transfers ("فلوسك في مكان واحد.")
class WalletsScreen extends StatefulWidget {
  final Map<String, dynamic> data;
  final Future<void> Function(Map<String, dynamic>) onSave;
  const WalletsScreen({super.key, required this.data, required this.onSave});

  @override
  State<WalletsScreen> createState() => _WalletsScreenState();
}

class _WalletsScreenState extends State<WalletsScreen> {
  final _nameCtrl = TextEditingController();
  final _balCtrl = TextEditingController(text: '0');
  String _selectedBank = 'البنك الأهلي المصري';

  static const _banks = [
    'البنك الأهلي المصري', 'بنك مصر', 'CIB', 'QNB', 'بنك القاهرة',
    'فودافون كاش', 'إنستاباي', 'تيلدا', 'أورنج كاش', 'اتصالات كاش', 'كاش',
  ];

  @override
  Widget build(BuildContext context) {
    final wallets = List<Map<String, dynamic>>.from(widget.data['wallets'] ?? []);
    final cur = (widget.data['settings']?['baseCurrency'] ?? 'EGP').toString();
    return SubScreenWrapper(
      title: 'المحافظ والتحويل',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('فلوسك في مكان واحد.', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [MizanColors.heroTop, MizanColors.heroBottom], begin: Alignment.topRight, end: Alignment.bottomLeft),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFF1E2D42)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('إجمالي السيولة', style: TextStyle(fontSize: 12, color: MizanColors.mutedDark)),
                const SizedBox(height: 6),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text('${MizanState.totalBalance(widget.data).toStringAsFixed(2)} $cur', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: Colors.white)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ...wallets.map((w) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _mizanCard(
              context,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  BankLogoBadge(name: '${w['name']}', type: '${w['type']}'),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${w['name']}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        Text(w['type'] == 'cash' ? 'نقدي' : 'حساب / محفظة', style: const TextStyle(fontSize: 11, color: MizanColors.mutedDark)),
                      ],
                    ),
                  ),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text('${(num.tryParse('${w['balance'] ?? 0}') ?? 0).toStringAsFixed(0)} ${w['currency'] ?? cur}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
          )),
          const SizedBox(height: 12),
          _mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('إضافة محفظة أو حساب بنكي', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _selectedBank,
                  items: _banks.map((b) => DropdownMenuItem(value: b, child: Text(b, style: const TextStyle(fontSize: 13)))).toList(),
                  onChanged: (v) => setState(() => _selectedBank = v ?? _banks.first),
                  decoration: const InputDecoration(labelText: 'اختر البنك أو المحفظة'),
                ),
                const SizedBox(height: 10),
                TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'اسم مخصص (اختياري)')),
                const SizedBox(height: 10),
                TextField(controller: _balCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الرصيد الافتتاحي')),
                const SizedBox(height: 14),
                SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                    onPressed: () async {
                      final next = Map<String, dynamic>.from(widget.data);
                      final list = List<Map<String, dynamic>>.from(next['wallets'] ?? []);
                      list.add({
                        'id': 'w_${DateTime.now().millisecondsSinceEpoch}',
                        'name': _nameCtrl.text.trim().isNotEmpty ? _nameCtrl.text.trim() : _selectedBank,
                        'type': _selectedBank == 'كاش' ? 'cash' : 'bank',
                        'balance': double.tryParse(_balCtrl.text) ?? 0.0,
                        'currency': cur,
                      });
                      next['wallets'] = list;
                      await widget.onSave(next);
                      _nameCtrl.clear();
                      _balCtrl.text = '0';
                      if (mounted) setState(() {});
                    },
                    child: const Text('إضافة المحفظة', style: TextStyle(fontWeight: FontWeight.w700)),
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

/// 2. Installments & Country-Aware Subscriptions
class ObligationsScreen extends StatefulWidget {
  final Map<String, dynamic> data;
  final String country;
  final Future<void> Function(Map<String, dynamic>) onSave;
  const ObligationsScreen({super.key, required this.data, required this.country, required this.onSave});

  @override
  State<ObligationsScreen> createState() => _ObligationsScreenState();
}

class _ObligationsScreenState extends State<ObligationsScreen> {
  List<Map<String, dynamic>> _presets = [];

  @override
  void initState() {
    super.initState();
    _loadPresets();
  }

  Future<void> _loadPresets() async {
    final cur = (widget.data['settings']?['baseCurrency'] ?? 'EGP').toString();
    final items = await MizanBackend.fetchRegionalSubPrices(widget.country, cur);
    if (mounted) setState(() => _presets = items);
  }

  @override
  Widget build(BuildContext context) {
    final subs = List<Map<String, dynamic>>.from(widget.data['subscriptions'] ?? []);
    final cur = (widget.data['settings']?['baseCurrency'] ?? 'EGP').toString();
    return SubScreenWrapper(
      title: 'الأقساط والاشتراكات',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('أسعار محدّثة حسب بلدك', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, childAspectRatio: 2.2, crossAxisSpacing: 10, mainAxisSpacing: 10),
            itemCount: _presets.length,
            itemBuilder: (_, i) {
              final p = _presets[i];
              return InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () async {
                  final next = Map<String, dynamic>.from(widget.data);
                  final list = List<Map<String, dynamic>>.from(next['subscriptions'] ?? []);
                  list.insert(0, {'id': 'sub_${DateTime.now().millisecondsSinceEpoch}', 'name': p['nameAr'] ?? p['name'], 'amount': p['amount'], 'cycle': 'monthly'});
                  next['subscriptions'] = list;
                  await widget.onSave(next);
                  if (mounted) {
                    setState(() {});
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تمت إضافة ${p['nameAr'] ?? p['name']} ✓')));
                  }
                },
                child: _mizanCard(
                  context,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Row(
                    children: [
                      SubServiceBadge(name: '${p['name']}'),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${p['nameAr'] ?? p['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                            Text('${p['amount']} $cur', style: const TextStyle(fontSize: 10, color: MizanColors.emerald, fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 20),
          const Text('اشتراكاتك المسجلة', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          if (subs.isEmpty) const Text('مفيش اشتراكات مسجلة لسه — اضغط على أي خدمة فوق لإضافتها.', style: TextStyle(fontSize: 12, color: MizanColors.mutedDark)),
          ...subs.map((s) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _mizanCard(
              context,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  SubServiceBadge(name: '${s['name']}'),
                  const SizedBox(width: 12),
                  Expanded(child: Text('${s['name']}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
                  Text('${s['amount']} $cur', style: const TextStyle(fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          )),
        ],
      ),
    );
  }
}

/// 3. Gam'eya with Payout Date
class GameyaScreen extends StatefulWidget {
  final Map<String, dynamic> data;
  final Future<void> Function(Map<String, dynamic>) onSave;
  const GameyaScreen({super.key, required this.data, required this.onSave});

  @override
  State<GameyaScreen> createState() => _GameyaScreenState();
}

class _GameyaScreenState extends State<GameyaScreen> {
  final _nameCtrl = TextEditingController();
  final _shareCtrl = TextEditingController();
  final _membersCtrl = TextEditingController(text: '10');
  DateTime? _payoutDate;

  @override
  Widget build(BuildContext context) {
    final gameyas = List<Map<String, dynamic>>.from(widget.data['gameyas'] ?? []);
    final cur = (widget.data['settings']?['baseCurrency'] ?? 'EGP').toString();
    return SubScreenWrapper(
      title: 'الجمعيات والتحديات',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ...gameyas.map((g) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _mizanCard(
              context,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${g['name']}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text('موعد قبض دورك: ${g['payoutDate'] ?? 'غير محدد'}', style: const TextStyle(fontSize: 11, color: MizanColors.mutedDark)),
                    ],
                  ),
                  Text('${g['monthlyShare']} $cur/شهر', style: const TextStyle(color: MizanColors.emerald, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          )),
          const SizedBox(height: 12),
          _mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('إضافة جمعية جديدة بموعد القبض', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'اسم الجمعية')),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextField(controller: _shareCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'القسط الشهري'))),
                    const SizedBox(width: 10),
                    Expanded(child: TextField(controller: _membersCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'عدد الأفراد'))),
                  ],
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  icon: const Icon(Icons.calendar_today_rounded, size: 16),
                  label: Text(_payoutDate == null ? 'اختر تاريخ قبض دورك' : 'تاريخ القبض: ${_payoutDate!.toIso8601String().substring(0, 10)}'),
                  onPressed: () async {
                    final picked = await showDatePicker(context: context, firstDate: DateTime(2025), lastDate: DateTime(2032), initialDate: DateTime.now());
                    if (picked != null) setState(() => _payoutDate = picked);
                  },
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                    onPressed: () async {
                      if (_nameCtrl.text.trim().isEmpty || _shareCtrl.text.trim().isEmpty) return;
                      final next = Map<String, dynamic>.from(widget.data);
                      final list = List<Map<String, dynamic>>.from(next['gameyas'] ?? []);
                      list.add({
                        'id': 'gm_${DateTime.now().millisecondsSinceEpoch}',
                        'name': _nameCtrl.text.trim(),
                        'monthlyShare': double.tryParse(_shareCtrl.text) ?? 0.0,
                        'totalMembers': int.tryParse(_membersCtrl.text) ?? 10,
                        'payoutDate': _payoutDate?.toIso8601String().substring(0, 10) ?? '',
                        'payoutCollected': false,
                      });
                      next['gameyas'] = list;
                      await widget.onSave(next);
                      _nameCtrl.clear(); _shareCtrl.clear();
                      if (mounted) setState(() {});
                    },
                    child: const Text('حفظ الجمعية', style: TextStyle(fontWeight: FontWeight.w700)),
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

/// 4. Financial Simulator ("قبل ما تشتري، شوف الصورة كاملة.")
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

    return SubScreenWrapper(
      title: 'المحاكي المالي',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('قبل ما تشتري، شوف الصورة كاملة.', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          _mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('سعر الحاجة اللي ناوي تشتريها', style: TextStyle(fontSize: 12, color: MizanColors.mutedDark)),
                const SizedBox(height: 8),
                TextField(
                  controller: _amtCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                  decoration: InputDecoration(suffixText: cur),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _mizanCard(
            context,
            borderColor: (isSafe ? MizanColors.emerald : MizanColors.danger).withOpacity(0.5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(isSafe ? 'قرار آمن ✓' : 'هتتجاوز المتاح للصرف!', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: isSafe ? MizanColors.emerald : MizanColors.danger)),
                const SizedBox(height: 8),
                const Text('المتاح للصرف بأمان بعد الشراء:', style: TextStyle(fontSize: 12, color: MizanColors.mutedDark)),
                const SizedBox(height: 4),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text('${remaining.toStringAsFixed(2)} $cur', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: isSafe ? MizanColors.emerald : MizanColors.danger)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 5. Zakat Calculator (2.5%)
class ZakatScreen extends StatelessWidget {
  final Map<String, dynamic> data;
  const ZakatScreen({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final bal = MizanState.totalBalance(data);
    final gold24 = (num.tryParse('${data['marketRates']?['gold24Egp'] ?? 5314}') ?? 5314).toDouble();
    final nisab = gold24 * 85;
    final due = bal >= nisab ? bal * 0.025 : 0.0;
    final cur = (data['settings']?['baseCurrency'] ?? 'EGP').toString();

    return SubScreenWrapper(
      title: 'حاسبة الزكاة',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _mizanCard(
            context,
            borderColor: MizanColors.gold.withOpacity(0.45),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('نصاب الزكاة (85 جم ذهب 24)', style: TextStyle(fontSize: 12, color: MizanColors.gold)),
                const SizedBox(height: 4),
                Text('${nisab.toStringAsFixed(0)} $cur', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                const Divider(height: 24),
                const Text('الزكاة المستحقة (2.5%) عند مرور الحول:', style: TextStyle(fontSize: 12, color: MizanColors.mutedDark)),
                const SizedBox(height: 4),
                Text(due > 0 ? '${due.toStringAsFixed(0)} $cur' : 'لم يبلغ الرصيد النصاب بعد', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: MizanColors.emerald)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 6. Mizan Plus Paywall & Promo Code ("مساحة أكبر لفهم فلوسك.")
class PlusScreen extends StatefulWidget {
  const PlusScreen({super.key});

  @override
  State<PlusScreen> createState() => _PlusScreenState();
}

class _PlusScreenState extends State<PlusScreen> {
  final _codeCtrl = TextEditingController();
  String? _msg;

  @override
  Widget build(BuildContext context) {
    return SubScreenWrapper(
      title: 'Mizan Plus',
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Center(child: MizanLogo(height: 32, isDark: true, isAr: true)),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: MizanColors.goldBg,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: MizanColors.gold.withOpacity(0.45)),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('MIZAN PLUS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: MizanColors.gold, letterSpacing: 1.2)),
                SizedBox(height: 8),
                Text('مساحة أكبر لفهم فلوسك.', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: Colors.white)),
                SizedBox(height: 10),
                Text('• بدون إعلانات نهائياً\n• مستشار مالي ذكي غير محدود\n• مسح الفواتير بالكاميرا (OCR)\n• محافظ وأهداف غير محدودة', style: TextStyle(fontSize: 13, height: 1.7, color: Colors.white70)),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('عندك كود تفعيل أو خصم؟', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                TextField(controller: _codeCtrl, decoration: const InputDecoration(hintText: 'MIZAN-XXXX')),
                if (_msg != null) ...[const SizedBox(height: 8), Text(_msg!, style: const TextStyle(fontSize: 12, color: MizanColors.emerald))],
                const SizedBox(height: 12),
                SizedBox(
                  height: 46,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: MizanColors.gold, foregroundColor: MizanColors.charcoal, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                    onPressed: () async {
                      if (_codeCtrl.text.trim().isEmpty) return;
                      final res = await MizanBackend.redeemPromo(_codeCtrl.text);
                      if (mounted) setState(() => _msg = res);
                    },
                    child: const Text('تفعيل الكود', style: TextStyle(fontWeight: FontWeight.w700)),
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

/// 7. Account Settings & Biometrics (Auto-Salary + Native Biometric + PIN + Sign Out)
class SettingsScreen extends StatefulWidget {
  final Map<String, dynamic> data;
  final Future<void> Function(Map<String, dynamic>) onSave;
  final VoidCallback onSignedOut;
  const SettingsScreen({super.key, required this.data, required this.onSave, required this.onSignedOut});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late TextEditingController _incomeCtrl;
  late TextEditingController _savingsCtrl;
  late TextEditingController _paydayCtrl;
  late TextEditingController _pinCtrl;
  late bool _autoSalary;
  late bool _lockEnabled;

  @override
  void initState() {
    super.initState();
    final s = Map<String, dynamic>.from(widget.data['settings'] ?? {});
    _incomeCtrl = TextEditingController(text: '${s['monthlyIncome'] ?? 0}');
    _savingsCtrl = TextEditingController(text: '${s['monthlySavingsGoal'] ?? 0}');
    _paydayCtrl = TextEditingController(text: '${s['salaryPayday'] ?? 25}');
    _pinCtrl = TextEditingController(text: '${s['appPin'] ?? ''}');
    _autoSalary = s['autoSalaryEnabled'] == true;
    _lockEnabled = s['appLockEnabled'] == true;
  }

  @override
  Widget build(BuildContext context) {
    return SubScreenWrapper(
      title: 'إعدادات الحساب والأمان',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('الدخل والمرتب الشهري التلقائي', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                TextField(controller: _incomeCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'المرتب الشهري')),
                const SizedBox(height: 10),
                TextField(controller: _savingsCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الادخار المحجوز شهرياً')),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('تذكير نزول المرتب الشهري', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  subtitle: const Text('يصلك إشعار يوم القبض لتأكيد الإضافة لمحفظتك', style: TextStyle(fontSize: 11, color: MizanColors.mutedDark)),
                  activeColor: MizanColors.emerald,
                  value: _autoSalary,
                  onChanged: (v) => setState(() => _autoSalary = v),
                ),
                if (_autoSalary)
                  TextField(controller: _paydayCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'يوم القبض كل شهر (1 - 31)')),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('الأمان وبصمة الجهاز', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('قفل التطبيق بالبصمة والـ PIN', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  activeColor: MizanColors.emerald,
                  value: _lockEnabled,
                  onChanged: (v) async {
                    if (v) {
                      final avail = await BiometricService.isAvailable();
                      if (avail) {
                        final ok = await BiometricService.authenticate(isAr: true);
                        if (!ok) return;
                      }
                    }
                    setState(() => _lockEnabled = v);
                  },
                ),
                TextField(controller: _pinCtrl, maxLength: 4, obscureText: true, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'رمز PIN احتياطي (4 أرقام)')),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 50,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              onPressed: () async {
                final next = Map<String, dynamic>.from(widget.data);
                final s = Map<String, dynamic>.from(next['settings'] ?? {});
                s['monthlyIncome'] = double.tryParse(_incomeCtrl.text) ?? 0.0;
                s['monthlySavingsGoal'] = double.tryParse(_savingsCtrl.text) ?? 0.0;
                s['salaryPayday'] = (int.tryParse(_paydayCtrl.text) ?? 25).clamp(1, 31);
                s['autoSalaryEnabled'] = _autoSalary;
                s['appLockEnabled'] = _lockEnabled;
                s['appPin'] = _pinCtrl.text.trim();
                next['settings'] = s;
                await widget.onSave(next);
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ الإعدادات بنجاح ✓')));
              },
              child: const Text('حفظ التعديلات', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48), side: BorderSide(color: MizanColors.danger.withOpacity(0.4)), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
            icon: const Icon(Icons.logout_rounded, color: MizanColors.danger),
            label: const Text('تسجيل الخروج', style: TextStyle(color: MizanColors.danger, fontWeight: FontWeight.w600)),
            onPressed: () async {
              await Supabase.instance.client.auth.signOut();
              if (mounted) {
                Navigator.of(context).pop();
                widget.onSignedOut();
              }
            },
          ),
        ],
      ),
    );
  }
}
