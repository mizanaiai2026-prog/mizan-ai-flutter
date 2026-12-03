import 'package:flutter/material.dart';
import '../core/models/mizan_state.dart';
import '../core/services/mizan_backend.dart';
import '../core/theme/mizan_theme.dart';
import '../widgets/mizan_badges.dart';

class SubPageShell extends StatelessWidget {
  final String title;
  final Widget child;
  final bool isAr;
  const SubPageShell({super.key, required this.title, required this.child, this.isAr = true});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(title: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)), centerTitle: true, backgroundColor: Colors.transparent, elevation: 0),
        body: child,
      ),
    );
  }
}

/// 1. WALLETS & INTERNAL TRANSFERS
class WalletsScreen extends StatefulWidget {
  final Map<String, dynamic> data;
  final Future<void> Function(Map<String, dynamic>) onSave;
  const WalletsScreen({super.key, required this.data, required this.onSave});

  @override
  State<WalletsScreen> createState() => _WalletsScreenState();
}

class _WalletsScreenState extends State<WalletsScreen> {
  String _quickType = 'bank';
  String _selectedBank = 'البنك الأهلي المصري';
  String _selectedEwallet = 'فودافون كاش';
  final _nameCtrl = TextEditingController();
  final _balCtrl = TextEditingController(text: '0');

  // Transfer state
  String? _fromId;
  String? _toId;
  final _transferAmtCtrl = TextEditingController();

  static const _banks = ['البنك الأهلي المصري', 'بنك مصر', 'CIB', 'QNB', 'بنك القاهرة', 'بنك الإسكندرية'];
  static const _ewallets = ['فودافون كاش', 'إنستاباي', 'تيلدا', 'أورنج كاش', 'اتصالات كاش'];

  @override
  Widget build(BuildContext context) {
    final wallets = List<Map<String, dynamic>>.from(widget.data['wallets'] ?? []);
    final cur = (widget.data['settings']?['baseCurrency'] ?? 'EGP').toString();
    if (wallets.length >= 2) {
      _fromId ??= '${wallets[0]['id']}';
      _toId ??= '${wallets[1]['id']}';
    }

    return SubPageShell(
      title: 'المحافظ والتحويل',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('فلوسك في مكان واحد.', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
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
            child: mizanCard(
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
                        Text(w['type'] == 'cash' ? 'نقدي' : w['type'] == 'ewallet' ? 'محفظة إلكترونية' : 'حساب بنكي', style: const TextStyle(fontSize: 11, color: MizanColors.mutedDark)),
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

          // Internal Transfer Card
          if (wallets.length >= 2) ...[
            const SizedBox(height: 8),
            mizanCard(
              context,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('تحويل داخلي بين محافظك', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _fromId,
                          items: wallets.map((w) => DropdownMenuItem(value: '${w['id']}', child: Text('${w['name']}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)))).toList(),
                          onChanged: (v) => setState(() => _fromId = v),
                          decoration: const InputDecoration(labelText: 'من'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _toId,
                          items: wallets.map((w) => DropdownMenuItem(value: '${w['id']}', child: Text('${w['name']}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)))).toList(),
                          onChanged: (v) => setState(() => _toId = v),
                          decoration: const InputDecoration(labelText: 'إلى'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(controller: _transferAmtCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'المبلغ ($cur)')),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: MizanColors.royalBlue, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(44), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                    onPressed: () async {
                      final amt = double.tryParse(_transferAmtCtrl.text) ?? 0;
                      if (amt <= 0 || _fromId == _toId) return;
                      final next = Map<String, dynamic>.from(widget.data);
                      final list = List<Map<String, dynamic>>.from(next['wallets'] ?? []);
                      for (final w in list) {
                        if ('${w['id']}' == _fromId) w['balance'] = (num.tryParse('${w['balance'] ?? 0}') ?? 0).toDouble() - amt;
                        if ('${w['id']}' == _toId) w['balance'] = (num.tryParse('${w['balance'] ?? 0}') ?? 0).toDouble() + amt;
                      }
                      next['wallets'] = list;
                      await widget.onSave(next);
                      _transferAmtCtrl.clear();
                      if (mounted) {
                        setState(() {});
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم التحويل الداخلي بنجاح ✓')));
                      }
                    },
                    child: const Text('تنفيذ التحويل', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 14),
          // Add Wallet Card (Bank / E-Wallet / Cash)
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('إضافة محفظة أو حساب بنكي جديد', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    ChoiceChip(label: const Text('بنك', style: TextStyle(fontSize: 11)), selected: _quickType == 'bank', onSelected: (_) => setState(() => _quickType = 'bank')),
                    const SizedBox(width: 6),
                    ChoiceChip(label: const Text('محفظة إلكترونية', style: TextStyle(fontSize: 11)), selected: _quickType == 'ewallet', onSelected: (_) => setState(() => _quickType = 'ewallet')),
                    const SizedBox(width: 6),
                    ChoiceChip(label: const Text('كاش', style: TextStyle(fontSize: 11)), selected: _quickType == 'cash', onSelected: (_) => setState(() => _quickType = 'cash')),
                  ],
                ),
                const SizedBox(height: 10),
                if (_quickType == 'bank')
                  DropdownButtonFormField<String>(
                    value: _selectedBank,
                    items: _banks.map((b) => DropdownMenuItem(value: b, child: Text(b, style: const TextStyle(fontSize: 13)))).toList(),
                    onChanged: (v) => setState(() => _selectedBank = v ?? _banks.first),
                    decoration: const InputDecoration(labelText: 'اختر البنك'),
                  ),
                if (_quickType == 'ewallet')
                  DropdownButtonFormField<String>(
                    value: _selectedEwallet,
                    items: _ewallets.map((b) => DropdownMenuItem(value: b, child: Text(b, style: const TextStyle(fontSize: 13)))).toList(),
                    onChanged: (v) => setState(() => _selectedEwallet = v ?? _ewallets.first),
                    decoration: const InputDecoration(labelText: 'اختر المحفظة'),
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
                      final defaultName = _quickType == 'bank' ? _selectedBank : _quickType == 'ewallet' ? _selectedEwallet : 'كاش';
                      final next = Map<String, dynamic>.from(widget.data);
                      final list = List<Map<String, dynamic>>.from(next['wallets'] ?? []);
                      list.add({
                        'id': 'w_${DateTime.now().millisecondsSinceEpoch}',
                        'name': _nameCtrl.text.trim().isNotEmpty ? _nameCtrl.text.trim() : defaultName,
                        'type': _quickType,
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

/// 2. DEBTS & SPLIT (ليك / عليك)
class DebtsScreen extends StatefulWidget {
  final Map<String, dynamic> data;
  final Future<void> Function(Map<String, dynamic>) onSave;
  const DebtsScreen({super.key, required this.data, required this.onSave});

  @override
  State<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends State<DebtsScreen> {
  final _personCtrl = TextEditingController();
  final _amtCtrl = TextEditingController();
  String _dir = 'owed_to_me'; // owed_to_me | i_owe

  @override
  Widget build(BuildContext context) {
    final debts = List<Map<String, dynamic>>.from(widget.data['debts'] ?? []);
    final cur = (widget.data['settings']?['baseCurrency'] ?? 'EGP').toString();
    double owedToMe = 0, iOwe = 0;
    for (final d in debts) {
      if (d['settled'] == true) continue;
      final rem = (num.tryParse('${d['amount'] ?? 0}') ?? 0).toDouble() - (num.tryParse('${d['paidAmount'] ?? 0}') ?? 0).toDouble();
      if (d['direction'] == 'owed_to_me') owedToMe += rem; else iOwe += rem;
    }

    return SubPageShell(
      title: 'الديون والمستحقات',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(child: mizanCard(context, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('فلوس ليك', style: TextStyle(fontSize: 11, color: MizanColors.mutedDark)), const SizedBox(height: 4), Text('${owedToMe.toStringAsFixed(0)} $cur', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: MizanColors.emerald))]))),
              const SizedBox(width: 10),
              Expanded(child: mizanCard(context, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('فلوس عليك', style: TextStyle(fontSize: 11, color: MizanColors.mutedDark)), const SizedBox(height: 4), Text('${iOwe.toStringAsFixed(0)} $cur', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: MizanColors.danger))]))),
            ],
          ),
          const SizedBox(height: 14),
          ...debts.map((d) {
            final isSettled = d['settled'] == true;
            final isForMe = d['direction'] == 'owed_to_me';
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: mizanCard(
                context,
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${d['person']}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, decoration: isSettled ? TextDecoration.lineThrough : null)),
                          Text(isForMe ? 'ليك عنده' : 'عليك ليه', style: TextStyle(fontSize: 11, color: isForMe ? MizanColors.emerald : MizanColors.danger)),
                        ],
                      ),
                    ),
                    Text('${d['amount']} $cur', style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(width: 8),
                    if (!isSettled)
                      TextButton(
                        onPressed: () async {
                          final next = Map<String, dynamic>.from(widget.data);
                          final list = List<Map<String, dynamic>>.from(next['debts'] ?? []);
                          for (final item in list) {
                            if (item['id'] == d['id']) item['settled'] = true;
                          }
                          next['debts'] = list;
                          await widget.onSave(next);
                          if (mounted) setState(() {});
                        },
                        child: const Text('تم السداد', style: TextStyle(color: MizanColors.emerald, fontSize: 11, fontWeight: FontWeight.w700)),
                      ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 10),
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('تسجيل دين جديد', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    ChoiceChip(label: const Text('ليك عند حد'), selected: _dir == 'owed_to_me', onSelected: (_) => setState(() => _dir = 'owed_to_me')),
                    const SizedBox(width: 8),
                    ChoiceChip(label: const Text('عليك لحد'), selected: _dir == 'i_owe', onSelected: (_) => setState(() => _dir = 'i_owe')),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(controller: _personCtrl, decoration: const InputDecoration(labelText: 'اسم الشخص')),
                const SizedBox(height: 10),
                TextField(controller: _amtCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'المبلغ ($cur)')),
                const SizedBox(height: 12),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal, minimumSize: const Size.fromHeight(46), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  onPressed: () async {
                    final amt = double.tryParse(_amtCtrl.text) ?? 0;
                    if (_personCtrl.text.trim().isEmpty || amt <= 0) return;
                    final next = Map<String, dynamic>.from(widget.data);
                    final list = List<Map<String, dynamic>>.from(next['debts'] ?? []);
                    list.insert(0, {'id': 'db_${DateTime.now().millisecondsSinceEpoch}', 'person': _personCtrl.text.trim(), 'amount': amt, 'paidAmount': 0, 'direction': _dir, 'settled': false});
                    next['debts'] = list;
                    await widget.onSave(next);
                    _personCtrl.clear(); _amtCtrl.clear();
                    if (mounted) setState(() {});
                  },
                  child: const Text('حفظ الدين', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 3. OBLIGATIONS: INSTALLMENTS + COUNTRY-AWARE SUBSCRIPTIONS (Plus Gate on 1-Tap Presets)
class ObligationsScreen extends StatefulWidget {
  final Map<String, dynamic> data;
  final String country;
  final bool isPlus;
  final VoidCallback onRequirePlus;
  final Future<void> Function(Map<String, dynamic>) onSave;
  const ObligationsScreen({super.key, required this.data, required this.country, required this.isPlus, required this.onRequirePlus, required this.onSave});

  @override
  State<ObligationsScreen> createState() => _ObligationsScreenState();
}

class _ObligationsScreenState extends State<ObligationsScreen> {
  List<Map<String, dynamic>> _presets = [];
  final _insTitleCtrl = TextEditingController();
  final _insAmtCtrl = TextEditingController();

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
    final installments = List<Map<String, dynamic>>.from(widget.data['installments'] ?? []);
    final cur = (widget.data['settings']?['baseCurrency'] ?? 'EGP').toString();

    return SubPageShell(
      title: 'الأقساط والاشتراكات',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('اشتراكات سريعة (أسعار بلدك)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              if (!widget.isPlus)
                Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), decoration: BoxDecoration(color: MizanColors.goldBg, borderRadius: BorderRadius.circular(6)), child: const Text('PLUS', style: TextStyle(fontSize: 9, color: MizanColors.gold, fontWeight: FontWeight.w700))),
            ],
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, childAspectRatio: 2.15, crossAxisSpacing: 10, mainAxisSpacing: 10),
            itemCount: _presets.length,
            itemBuilder: (_, i) {
              final p = _presets[i];
              return InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () async {
                  if (!widget.isPlus) { widget.onRequirePlus(); return; }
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
                child: mizanCard(
                  context,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Row(
                    children: [
                      SubServiceBadge(name: '${p['name']}'),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start,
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
          const SizedBox(height: 8),
          ...subs.map((s) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: mizanCard(context, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10), child: Row(children: [SubServiceBadge(name: '${s['name']}'), const SizedBox(width: 12), Expanded(child: Text('${s['name']}', style: const TextStyle(fontWeight: FontWeight.w600))), Text('${s['amount']} $cur', style: const TextStyle(fontWeight: FontWeight.w700))])),
          )),
          const Divider(height: 30),
          const Text('الأقساط الشهرية', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          ...installments.map((ins) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: mizanCard(context, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('${ins['title']}', style: const TextStyle(fontWeight: FontWeight.w600)), Text('${ins['monthlyAmount']} $cur/شهر', style: const TextStyle(color: MizanColors.gold, fontWeight: FontWeight.w700))])),
          )),
          const SizedBox(height: 8),
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('إضافة قسط شهري', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                TextField(controller: _insTitleCtrl, decoration: const InputDecoration(labelText: 'اسم القسط (مثال: موبايل / سيارة)')),
                const SizedBox(height: 8),
                TextField(controller: _insAmtCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'القسط الشهري ($cur)')),
                const SizedBox(height: 10),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal),
                  onPressed: () async {
                    final amt = double.tryParse(_insAmtCtrl.text) ?? 0;
                    if (_insTitleCtrl.text.trim().isEmpty || amt <= 0) return;
                    final next = Map<String, dynamic>.from(widget.data);
                    final list = List<Map<String, dynamic>>.from(next['installments'] ?? []);
                    list.insert(0, {'id': 'ins_${DateTime.now().millisecondsSinceEpoch}', 'title': _insTitleCtrl.text.trim(), 'monthlyAmount': amt});
                    next['installments'] = list;
                    await widget.onSave(next);
                    _insTitleCtrl.clear(); _insAmtCtrl.clear();
                    if (mounted) setState(() {});
                  },
                  child: const Text('إضافة القسط', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 4. SAVINGS GOALS + GAM'EYA (WITH PAYOUT DATE) + CHALLENGES
class SavingsScreen extends StatefulWidget {
  final Map<String, dynamic> data;
  final Future<void> Function(Map<String, dynamic>) onSave;
  const SavingsScreen({super.key, required this.data, required this.onSave});

  @override
  State<SavingsScreen> createState() => _SavingsScreenState();
}

class _SavingsScreenState extends State<SavingsScreen> {
  final _goalTitleCtrl = TextEditingController();
  final _goalTargetCtrl = TextEditingController();
  final _gmNameCtrl = TextEditingController();
  final _gmShareCtrl = TextEditingController();
  final _gmMembersCtrl = TextEditingController(text: '10');
  DateTime? _payoutDate;

  @override
  Widget build(BuildContext context) {
    final goals = List<Map<String, dynamic>>.from(widget.data['goals'] ?? []);
    final gameyas = List<Map<String, dynamic>>.from(widget.data['gameyas'] ?? []);
    final cur = (widget.data['settings']?['baseCurrency'] ?? 'EGP').toString();

    return SubPageShell(
      title: 'الأهداف والجمعيات',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('أهداف الادخار', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          ...goals.map((g) {
            final saved = (num.tryParse('${g['saved'] ?? 0}') ?? 0).toDouble();
            final target = (num.tryParse('${g['target'] ?? 1}') ?? 1).toDouble();
            final pct = (saved / target).clamp(0.0, 1.0);
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: mizanCard(
                context,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('${g['title']}', style: const TextStyle(fontWeight: FontWeight.w700)), Text('${saved.toStringAsFixed(0)} / ${target.toStringAsFixed(0)} $cur', style: const TextStyle(fontSize: 12, color: MizanColors.emerald))]),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(value: pct, backgroundColor: Colors.white12, color: MizanColors.emerald, borderRadius: BorderRadius.circular(8)),
                  ],
                ),
              ),
            );
          }),
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('هدف ادخار جديد', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                TextField(controller: _goalTitleCtrl, decoration: const InputDecoration(labelText: 'اسم الهدف (مثال: صندوق طوارئ / سفر)')),
                const SizedBox(height: 8),
                TextField(controller: _goalTargetCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'المبلغ المستهدف ($cur)')),
                const SizedBox(height: 10),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal),
                  onPressed: () async {
                    final target = double.tryParse(_goalTargetCtrl.text) ?? 0;
                    if (_goalTitleCtrl.text.trim().isEmpty || target <= 0) return;
                    final next = Map<String, dynamic>.from(widget.data);
                    final list = List<Map<String, dynamic>>.from(next['goals'] ?? []);
                    list.insert(0, {'id': 'gl_${DateTime.now().millisecondsSinceEpoch}', 'title': _goalTitleCtrl.text.trim(), 'target': target, 'saved': 0.0});
                    next['goals'] = list;
                    await widget.onSave(next);
                    _goalTitleCtrl.clear(); _goalTargetCtrl.clear();
                    if (mounted) setState(() {});
                  },
                  child: const Text('إضافة الهدف', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),

          const Divider(height: 32),
          const Text('الجمعيات وموعد قبض دورك', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          ...gameyas.map((g) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: mizanCard(
              context,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${g['name']}', style: const TextStyle(fontWeight: FontWeight.w700)), Text('تاريخ القبض: ${g['payoutDate'] ?? 'غير محدد'}', style: const TextStyle(fontSize: 11, color: MizanColors.mutedDark))]),
                  Text('${g['monthlyShare']} $cur/شهر', style: const TextStyle(color: MizanColors.gold, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          )),
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('إضافة جمعية جديدة', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                TextField(controller: _gmNameCtrl, decoration: const InputDecoration(labelText: 'اسم الجمعية')),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: TextField(controller: _gmShareCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'القسط الشهري'))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: _gmMembersCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'عدد الأفراد'))),
                  ],
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.calendar_today_rounded, size: 16),
                  label: Text(_payoutDate == null ? 'اختر تاريخ قبض دورك' : 'تاريخ القبض: ${_payoutDate!.toIso8601String().substring(0, 10)}'),
                  onPressed: () async {
                    final picked = await showDatePicker(context: context, firstDate: DateTime(2025), lastDate: DateTime(2032), initialDate: DateTime.now());
                    if (picked != null) setState(() => _payoutDate = picked);
                  },
                ),
                const SizedBox(height: 10),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: MizanColors.gold, foregroundColor: MizanColors.charcoal),
                  onPressed: () async {
                    if (_gmNameCtrl.text.trim().isEmpty || _gmShareCtrl.text.trim().isEmpty) return;
                    final next = Map<String, dynamic>.from(widget.data);
                    final list = List<Map<String, dynamic>>.from(next['gameyas'] ?? []);
                    list.add({
                      'id': 'gm_${DateTime.now().millisecondsSinceEpoch}',
                      'name': _gmNameCtrl.text.trim(),
                      'monthlyShare': double.tryParse(_gmShareCtrl.text) ?? 0.0,
                      'totalMembers': int.tryParse(_gmMembersCtrl.text) ?? 10,
                      'payoutDate': _payoutDate?.toIso8601String().substring(0, 10) ?? '',
                      'payoutCollected': false,
                    });
                    next['gameyas'] = list;
                    await widget.onSave(next);
                    _gmNameCtrl.clear(); _gmShareCtrl.clear();
                    if (mounted) setState(() {});
                  },
                  child: const Text('حفظ الجمعية', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
