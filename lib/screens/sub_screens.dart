import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/models/mizan_state.dart';
import '../core/services/biometric_service.dart';
import '../core/services/mizan_backend.dart';
import '../core/theme/mizan_theme.dart';
import '../widgets/mizan_badges.dart';

class SubScreenWrapper extends StatelessWidget {
  final String title;
  final Widget child;
  const SubScreenWrapper({super.key, required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)), centerTitle: true, backgroundColor: Colors.transparent, elevation: 0),
        body: child,
      ),
    );
  }
}

/// 1. Wallets & Transfers with Bank Logos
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
    'فودافون كاش', 'إنستاباي', 'تيلدا', 'كاش',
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
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: MizanColors.heroNavy, borderRadius: BorderRadius.circular(20)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('إجمالي السيولة', style: TextStyle(fontSize: 12, color: MizanColors.mutedDark)),
                const SizedBox(height: 6),
                Text('${MizanState.totalBalance(widget.data).toStringAsFixed(0)} $cur', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: Colors.white)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ...wallets.map((w) => Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              leading: BankLogoBadge(name: '${w['name']}', type: '${w['type']}'),
              title: Text('${w['name']}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              trailing: Text('${w['balance']} ${w['currency'] ?? cur}', style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          )),
          const SizedBox(height: 16),
          const Text('إضافة محفظة أو حساب بنكي', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            value: _selectedBank,
            items: _banks.map((b) => DropdownMenuItem(value: b, child: Text(b))).toList(),
            onChanged: (v) => setState(() => _selectedBank = v ?? _banks.first),
            decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'اختر البنك أو المحفظة'),
          ),
          const SizedBox(height: 10),
          TextField(controller: _nameCtrl, decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'اسم مخصص (اختياري)')),
          const SizedBox(height: 10),
          TextField(controller: _balCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'الرصيد الافتتاحي')),
          const SizedBox(height: 12),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal, minimumSize: const Size.fromHeight(48)),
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
        ],
      ),
    );
  }
}

/// 2. Installments & Country-Aware Subscription Presets with Service Badges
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
          const Text('إضافة اشتراك بضغطة (أسعار محدّثة حسب بلدك)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, childAspectRatio: 2.3, crossAxisSpacing: 8, mainAxisSpacing: 8),
            itemCount: _presets.length,
            itemBuilder: (_, i) {
              final p = _presets[i];
              return InkWell(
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
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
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
                              Text('${p['amount']} $cur', style: const TextStyle(fontSize: 10, color: MizanColors.emerald, fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 20),
          const Text('اشتراكاتك الحالية', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          ...subs.map((s) => Card(
            child: ListTile(
              leading: SubServiceBadge(name: '${s['name']}'),
              title: Text('${s['name']}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              trailing: Text('${s['amount']} $cur', style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          )),
        ],
      ),
    );
  }
}

/// 3. Gam'eya (with Payout Date) & Savings Challenges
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
          ...gameyas.map((g) => Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              title: Text('${g['name']}', style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('تاريخ القبض: ${g['payoutDate'] ?? 'غير محدد'}'),
              trailing: Text('${g['monthlyShare']} $cur/شهر', style: const TextStyle(color: MizanColors.emerald, fontWeight: FontWeight.w700)),
            ),
          )),
          const SizedBox(height: 16),
          const Text('إضافة جمعية جديدة بموعد القبض', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          TextField(controller: _nameCtrl, decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'اسم الجمعية')),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: TextField(controller: _shareCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'القسط الشهري'))),
              const SizedBox(width: 8),
              Expanded(child: TextField(controller: _membersCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'عدد الأفراد'))),
            ],
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            icon: const Icon(Icons.calendar_today, size: 16),
            label: Text(_payoutDate == null ? 'اختر تاريخ قبض دورك' : 'تاريخ القبض: ${_payoutDate!.toIso8601String().substring(0, 10)}'),
            onPressed: () async {
              final picked = await showDatePicker(context: context, firstDate: DateTime(2025), lastDate: DateTime(2032), initialDate: DateTime.now());
              if (picked != null) setState(() => _payoutDate = picked);
            },
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal, minimumSize: const Size.fromHeight(48)),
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
        ],
      ),
    );
  }
}

/// 4. Account Settings (Auto-Salary Payday + Native Biometrics + PIN + Sign Out)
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
  late TextEditingController _paydayCtrl;
  late TextEditingController _pinCtrl;
  late bool _autoSalary;
  late bool _lockEnabled;

  @override
  void initState() {
    super.initState();
    final s = Map<String, dynamic>.from(widget.data['settings'] ?? {});
    _incomeCtrl = TextEditingController(text: '${s['monthlyIncome'] ?? 0}');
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
          const Text('المرتب الشهري التلقائي', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          TextField(controller: _incomeCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'المرتب الشهري')),
          SwitchListTile(
            title: const Text('تذكير نزول المرتب الشهري', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            subtitle: const Text('يصلك إشعار في يوم القبض للموافقة قبل الإضافة لحسابك', style: TextStyle(fontSize: 11)),
            activeColor: MizanColors.emerald,
            value: _autoSalary,
            onChanged: (v) => setState(() => _autoSalary = v),
          ),
          if (_autoSalary)
            TextField(controller: _paydayCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'يوم القبض كل شهر (1 - 31)')),
          const Divider(height: 32),
          const Text('الأمان وبصمة الهاتف', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          SwitchListTile(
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
          TextField(controller: _pinCtrl, maxLength: 4, obscureText: true, keyboardType: TextInputType.number, decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'رمز PIN احتياطي (4 أرقام)')),
          const SizedBox(height: 14),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal, minimumSize: const Size.fromHeight(48)),
            onPressed: () async {
              final next = Map<String, dynamic>.from(widget.data);
              final s = Map<String, dynamic>.from(next['settings'] ?? {});
              s['monthlyIncome'] = double.tryParse(_incomeCtrl.text) ?? 0.0;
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
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.logout, color: MizanColors.danger),
            label: const Text('تسجيل الخروج', style: TextStyle(color: MizanColors.danger)),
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
