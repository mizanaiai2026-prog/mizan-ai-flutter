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
        appBar: AppBar(
          title: Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white),
          ),
          centerTitle: true,
          foregroundColor: Colors.white,
          backgroundColor: MizanColors.royalBlue,
          flexibleSpace: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [MizanColors.royalBlueDark, MizanColors.royalBlue],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
            ),
          ),
          elevation: 0,
        ),
        body: child,
      ),
    );
  }
}

/// 1. WALLETS & INTERNAL TRANSFERS (100% BILINGUAL)
class WalletsScreen extends StatefulWidget {
  final bool isAr;
  final Map<String, dynamic> data;
  final Future<void> Function(Map<String, dynamic>) onSave;
  const WalletsScreen({super.key, required this.isAr, required this.data, required this.onSave});

  @override
  State<WalletsScreen> createState() => _WalletsScreenState();
}

class _WalletsScreenState extends State<WalletsScreen> {
  String _quickType = 'bank';
  String _selectedBank = 'البنك الأهلي المصري';
  String _selectedEwallet = 'فودافون كاش';
  final _nameCtrl = TextEditingController();
  final _balCtrl = TextEditingController(text: '0');

  String? _fromId;
  String? _toId;
  final _transferAmtCtrl = TextEditingController();

  static const _banks = ['البنك الأهلي المصري', 'بنك مصر', 'CIB', 'QNB', 'بنك القاهرة', 'بنك الإسكندرية'];
  static const _ewallets = ['فودافون كاش', 'إنستاباي', 'تيلدا', 'أورنج كاش', 'اتصالات كاش'];

  @override
  Widget build(BuildContext context) {
    final ar = widget.isAr;
    final wallets = List<Map<String, dynamic>>.from(widget.data['wallets'] ?? []);
    final cur = (widget.data['settings']?['baseCurrency'] ?? 'EGP').toString();
    if (wallets.length >= 2) {
      _fromId ??= '${wallets[0]['id']}';
      _toId ??= '${wallets[1]['id']}';
    }

    return SubPageShell(
      isAr: ar,
      title: ar ? 'المحافظ والتحويل' : 'Wallets & Transfers',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(ar ? 'فلوسك في مكان واحد.' : 'All your money in one place.', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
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
                Text(ar ? 'إجمالي السيولة' : 'Total Liquidity', style: const TextStyle(fontSize: 12, color: MizanColors.mutedDark)),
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
                        Text(MizanState.tWallet('${w['name']}', ar), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        Text(
                          w['type'] == 'cash' ? (ar ? 'نقدي' : 'Cash') : w['type'] == 'ewallet' ? (ar ? 'محفظة إلكترونية' : 'E-Wallet') : (ar ? 'حساب بنكي' : 'Bank Account'),
                          style: TextStyle(fontSize: 11, color: MizanColors.muted(context)),
                        ),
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

          if (wallets.length >= 2) ...[
            const SizedBox(height: 8),
            mizanCard(
              context,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(ar ? 'تحويل داخلي بين محافظك' : 'Internal Transfer', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _fromId,
                          items: wallets.map((w) => DropdownMenuItem(value: '${w['id']}', child: Text(MizanState.tWallet('${w['name']}', ar), overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)))).toList(),
                          onChanged: (v) => setState(() => _fromId = v),
                          decoration: InputDecoration(labelText: ar ? 'من' : 'From'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _toId,
                          items: wallets.map((w) => DropdownMenuItem(value: '${w['id']}', child: Text(MizanState.tWallet('${w['name']}', ar), overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)))).toList(),
                          onChanged: (v) => setState(() => _toId = v),
                          decoration: InputDecoration(labelText: ar ? 'إلى' : 'To'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(controller: _transferAmtCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: ar ? 'المبلغ ($cur)' : 'Amount ($cur)')),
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
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ar ? 'تم التحويل الداخلي بنجاح ✓' : 'Transfer completed ✓')));
                      }
                    },
                    child: Text(ar ? 'تنفيذ التحويل' : 'Transfer Now', style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 14),
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(ar ? 'إضافة محفظة أو حساب بنكي جديد' : 'Add New Wallet / Bank', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    ChoiceChip(label: Text(ar ? 'بنك' : 'Bank', style: const TextStyle(fontSize: 11)), selected: _quickType == 'bank', onSelected: (_) => setState(() => _quickType = 'bank')),
                    const SizedBox(width: 6),
                    ChoiceChip(label: Text(ar ? 'محفظة إلكترونية' : 'E-Wallet', style: const TextStyle(fontSize: 11)), selected: _quickType == 'ewallet', onSelected: (_) => setState(() => _quickType = 'ewallet')),
                    const SizedBox(width: 6),
                    ChoiceChip(label: Text(ar ? 'كاش' : 'Cash', style: const TextStyle(fontSize: 11)), selected: _quickType == 'cash', onSelected: (_) => setState(() => _quickType = 'cash')),
                  ],
                ),
                const SizedBox(height: 10),
                if (_quickType == 'bank')
                  DropdownButtonFormField<String>(
                    value: _selectedBank,
                    items: _banks.map((b) => DropdownMenuItem(value: b, child: Text(MizanState.tWallet(b, ar), style: const TextStyle(fontSize: 13)))).toList(),
                    onChanged: (v) => setState(() => _selectedBank = v ?? _banks.first),
                    decoration: InputDecoration(labelText: ar ? 'اختر البنك' : 'Select Bank'),
                  ),
                if (_quickType == 'ewallet')
                  DropdownButtonFormField<String>(
                    value: _selectedEwallet,
                    items: _ewallets.map((b) => DropdownMenuItem(value: b, child: Text(MizanState.tWallet(b, ar), style: const TextStyle(fontSize: 13)))).toList(),
                    onChanged: (v) => setState(() => _selectedEwallet = v ?? _ewallets.first),
                    decoration: InputDecoration(labelText: ar ? 'اختر المحفظة' : 'Select E-Wallet'),
                  ),
                const SizedBox(height: 10),
                TextField(controller: _nameCtrl, decoration: InputDecoration(labelText: ar ? 'اسم مخصص (اختياري)' : 'Custom Name (Optional)')),
                const SizedBox(height: 10),
                TextField(controller: _balCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: ar ? 'الرصيد الافتتاحي' : 'Opening Balance')),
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
                    child: Text(ar ? 'إضافة المحفظة' : 'Add Wallet', style: const TextStyle(fontWeight: FontWeight.w700)),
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

/// 2. DEBTS (100% BILINGUAL)
class DebtsScreen extends StatefulWidget {
  final bool isAr;
  final Map<String, dynamic> data;
  final Future<void> Function(Map<String, dynamic>) onSave;
  const DebtsScreen({super.key, required this.isAr, required this.data, required this.onSave});

  @override
  State<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends State<DebtsScreen> {
  final _personCtrl = TextEditingController();
  final _amtCtrl = TextEditingController();
  String _dir = 'owed_to_me';

  @override
  Widget build(BuildContext context) {
    final ar = widget.isAr;
    final debts = List<Map<String, dynamic>>.from(widget.data['debts'] ?? []);
    final cur = (widget.data['settings']?['baseCurrency'] ?? 'EGP').toString();
    double owedToMe = 0, iOwe = 0;
    for (final d in debts) {
      if (d['settled'] == true) continue;
      final rem = (num.tryParse('${d['amount'] ?? 0}') ?? 0).toDouble() - (num.tryParse('${d['paidAmount'] ?? 0}') ?? 0).toDouble();
      if (d['direction'] == 'owed_to_me') owedToMe += rem; else iOwe += rem;
    }

    return SubPageShell(
      isAr: ar,
      title: ar ? 'الديون والمستحقات' : 'Debts & Receivables',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(child: mizanCard(context, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(ar ? 'فلوس ليك' : 'Owed to Me', style: TextStyle(fontSize: 11, color: MizanColors.muted(context))), const SizedBox(height: 4), Text('${owedToMe.toStringAsFixed(0)} $cur', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: MizanColors.emerald))]))),
              const SizedBox(width: 10),
              Expanded(child: mizanCard(context, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(ar ? 'فلوس عليك' : 'I Owe', style: TextStyle(fontSize: 11, color: MizanColors.muted(context))), const SizedBox(height: 4), Text('${iOwe.toStringAsFixed(0)} $cur', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: MizanColors.danger))]))),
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
                          Text(isForMe ? (ar ? 'ليك عنده' : 'Owes you') : (ar ? 'عليك ليه' : 'You owe'), style: TextStyle(fontSize: 11, color: isForMe ? MizanColors.emerald : MizanColors.danger)),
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
                        child: Text(ar ? 'تم السداد' : 'Settle', style: const TextStyle(color: MizanColors.emerald, fontSize: 11, fontWeight: FontWeight.w700)),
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
                Text(ar ? 'تسجيل دين جديد' : 'Add New Debt', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    ChoiceChip(label: Text(ar ? 'ليك عند حد' : 'Owed to me'), selected: _dir == 'owed_to_me', onSelected: (_) => setState(() => _dir = 'owed_to_me')),
                    const SizedBox(width: 8),
                    ChoiceChip(label: Text(ar ? 'عليك لحد' : 'I owe'), selected: _dir == 'i_owe', onSelected: (_) => setState(() => _dir = 'i_owe')),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(controller: _personCtrl, decoration: InputDecoration(labelText: ar ? 'اسم الشخص' : 'Person Name')),
                const SizedBox(height: 10),
                TextField(controller: _amtCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: ar ? 'المبلغ ($cur)' : 'Amount ($cur)')),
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
                  child: Text(ar ? 'حفظ الدين' : 'Save Debt', style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 3. OBLIGATIONS: EDITABLE PRESET PRICES + CUSTOM SUBSCRIPTIONS + ADMIN PRESETS + INSTALLMENTS
class ObligationsScreen extends StatefulWidget {
  final bool isAr;
  final Map<String, dynamic> data;
  final Map<String, dynamic> globalSettings;
  final String country;
  final bool isPlus;
  final VoidCallback onRequirePlus;
  final Future<void> Function(Map<String, dynamic>) onSave;

  const ObligationsScreen({
    super.key,
    required this.isAr,
    required this.data,
    required this.globalSettings,
    required this.country,
    required this.isPlus,
    required this.onRequirePlus,
    required this.onSave,
  });

  @override
  State<ObligationsScreen> createState() => _ObligationsScreenState();
}

class _ObligationsScreenState extends State<ObligationsScreen> {
  List<Map<String, dynamic>> _presets = [];
  final _customSubNameCtrl = TextEditingController();
  final _customSubAmtCtrl = TextEditingController();
  final _insTitleCtrl = TextEditingController();
  final _insAmtCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadPresets();
  }

  Future<void> _loadPresets() async {
    final cur = (widget.data['settings']?['baseCurrency'] ?? 'EGP').toString();
    final items = await MizanBackend.fetchRegionalSubPrices(widget.country, cur, globalSettings: widget.globalSettings);
    if (mounted) setState(() => _presets = items);
  }

  void _addPresetWithEditablePrice(Map<String, dynamic> p, String cur) {
    final ar = widget.isAr;
    final priceCtrl = TextEditingController(text: '${p['amount']}');
    final displayName = ar ? '${p['nameAr'] ?? p['name']}' : '${p['name']}';

    showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
        child: AlertDialog(
          title: Text(ar ? 'إضافة $displayName' : 'Add $displayName', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          content: TextField(
            controller: priceCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: ar ? 'السعر الشهري ($cur) — يمكنك تعديله' : 'Monthly Price ($cur) — editable'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(ar ? 'إلغاء' : 'Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal),
              onPressed: () async {
                final amt = double.tryParse(priceCtrl.text) ?? (num.tryParse('${p['amount']}') ?? 0).toDouble();
                final next = Map<String, dynamic>.from(widget.data);
                final list = List<Map<String, dynamic>>.from(next['subscriptions'] ?? []);
                list.insert(0, {'id': 'sub_${DateTime.now().millisecondsSinceEpoch}', 'name': displayName, 'amount': amt, 'cycle': 'monthly'});
                next['subscriptions'] = list;
                await widget.onSave(next);
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) {
                  setState(() {});
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ar ? 'تمت إضافة $displayName ✓' : 'Added $displayName ✓')));
                }
              },
              child: Text(ar ? 'إضافة' : 'Add', style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }

  void _editExistingSubPrice(Map<String, dynamic> sub, String cur) {
    final ar = widget.isAr;
    final ctrl = TextEditingController(text: '${sub['amount']}');
    showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
        child: AlertDialog(
          title: Text(ar ? 'تعديل سعر ${sub['name']}' : 'Edit ${sub['name']} Price', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          content: TextField(controller: ctrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: ar ? 'السعر الجديد ($cur)' : 'New Price ($cur)')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(ar ? 'إلغاء' : 'Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal),
              onPressed: () async {
                final amt = double.tryParse(ctrl.text) ?? 0;
                if (amt <= 0) return;
                final next = Map<String, dynamic>.from(widget.data);
                final list = List<Map<String, dynamic>>.from(next['subscriptions'] ?? []);
                for (final item in list) {
                  if (item['id'] == sub['id']) item['amount'] = amt;
                }
                next['subscriptions'] = list;
                await widget.onSave(next);
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) setState(() {});
              },
              child: Text(ar ? 'حفظ' : 'Save', style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ar = widget.isAr;
    final subs = List<Map<String, dynamic>>.from(widget.data['subscriptions'] ?? []);
    final installments = List<Map<String, dynamic>>.from(widget.data['installments'] ?? []);
    final cur = (widget.data['settings']?['baseCurrency'] ?? 'EGP').toString();

    return SubPageShell(
      isAr: ar,
      title: ar ? 'الأقساط والاشتراكات' : 'Installments & Subscriptions',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(ar ? 'اشتراكات سريعة (اضغط للإضافة أو تعديل السعر)' : 'Quick Subscriptions (Tap to add & edit price)', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, childAspectRatio: 2.15, crossAxisSpacing: 10, mainAxisSpacing: 10),
            itemCount: _presets.length,
            itemBuilder: (_, i) {
              final p = _presets[i];
              return InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => _addPresetWithEditablePrice(p, cur),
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
                            Text(ar ? '${p['nameAr'] ?? p['name']}' : '${p['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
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
          const SizedBox(height: 14),
          // Add Custom Subscription
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(ar ? 'إضافة اشتراك مخصص جديد' : 'Add Custom Subscription', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(flex: 2, child: TextField(controller: _customSubNameCtrl, decoration: InputDecoration(labelText: ar ? 'اسم الاشتراك' : 'Name'))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: _customSubAmtCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: ar ? 'السعر' : 'Price'))),
                  ],
                ),
                const SizedBox(height: 10),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal),
                  onPressed: () async {
                    final amt = double.tryParse(_customSubAmtCtrl.text) ?? 0;
                    if (_customSubNameCtrl.text.trim().isEmpty || amt <= 0) return;
                    final next = Map<String, dynamic>.from(widget.data);
                    final list = List<Map<String, dynamic>>.from(next['subscriptions'] ?? []);
                    list.insert(0, {'id': 'sub_${DateTime.now().millisecondsSinceEpoch}', 'name': _customSubNameCtrl.text.trim(), 'amount': amt, 'cycle': 'monthly'});
                    next['subscriptions'] = list;
                    await widget.onSave(next);
                    _customSubNameCtrl.clear(); _customSubAmtCtrl.clear();
                    if (mounted) setState(() {});
                  },
                  child: Text(ar ? 'إضافة الاشتراك' : 'Add Subscription', style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),
          Text(ar ? 'اشتراكاتك المسجلة (اضغط لتعديل السعر)' : 'Your Active Subscriptions (Tap to edit price)', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          ...subs.map((s) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _editExistingSubPrice(s, cur),
              child: mizanCard(
                context,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    SubServiceBadge(name: '${s['name']}'),
                    const SizedBox(width: 12),
                    Expanded(child: Text('${s['name']}', style: const TextStyle(fontWeight: FontWeight.w600))),
                    Text('${s['amount']} $cur', style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(width: 6),
                    Icon(Icons.edit_outlined, size: 15, color: MizanColors.muted(context)),
                  ],
                ),
              ),
            ),
          )),

          const Divider(height: 30),
          Text(ar ? 'الأقساط الشهرية' : 'Monthly Installments', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          ...installments.map((ins) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: mizanCard(context, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('${ins['title']}', style: const TextStyle(fontWeight: FontWeight.w600)), Text('${ins['monthlyAmount']} $cur/${ar ? 'شهر' : 'mo'}', style: const TextStyle(color: MizanColors.gold, fontWeight: FontWeight.w700))])),
          )),
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(ar ? 'إضافة قسط شهري' : 'Add Monthly Installment', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                TextField(controller: _insTitleCtrl, decoration: InputDecoration(labelText: ar ? 'اسم القسط' : 'Installment Name')),
                const SizedBox(height: 8),
                TextField(controller: _insAmtCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: ar ? 'القسط الشهري ($cur)' : 'Monthly Amount ($cur)')),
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
                  child: Text(ar ? 'إضافة القسط' : 'Add Installment', style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 4. SAVINGS GOALS & GAM'EYA (100% BILINGUAL)
class SavingsScreen extends StatefulWidget {
  final bool isAr;
  final Map<String, dynamic> data;
  final Future<void> Function(Map<String, dynamic>) onSave;
  const SavingsScreen({super.key, required this.isAr, required this.data, required this.onSave});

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
    final ar = widget.isAr;
    final goals = List<Map<String, dynamic>>.from(widget.data['goals'] ?? []);
    final gameyas = List<Map<String, dynamic>>.from(widget.data['gameyas'] ?? []);
    final cur = (widget.data['settings']?['baseCurrency'] ?? 'EGP').toString();

    return SubPageShell(
      isAr: ar,
      title: ar ? 'الأهداف والجمعيات' : 'Goals & Gam\'eya',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(ar ? 'أهداف الادخار' : 'Savings Goals', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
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
                    LinearProgressIndicator(value: pct, backgroundColor: MizanColors.border(context), color: MizanColors.emerald, borderRadius: BorderRadius.circular(8)),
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
                Text(ar ? 'هدف ادخار جديد' : 'New Savings Goal', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                TextField(controller: _goalTitleCtrl, decoration: InputDecoration(labelText: ar ? 'اسم الهدف' : 'Goal Name')),
                const SizedBox(height: 8),
                TextField(controller: _goalTargetCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: ar ? 'المبلغ المستهدف ($cur)' : 'Target Amount ($cur)')),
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
                  child: Text(ar ? 'إضافة الهدف' : 'Add Goal', style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),

          const Divider(height: 32),
          Text(ar ? 'الجمعيات وموعد قبض دورك' : 'Gam\'eya & Payout Date', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          ...gameyas.map((g) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: mizanCard(
              context,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${g['name']}', style: const TextStyle(fontWeight: FontWeight.w700)), Text('${ar ? 'تاريخ القبض' : 'Payout'}: ${g['payoutDate'] ?? '—'}', style: TextStyle(fontSize: 11, color: MizanColors.muted(context)))]),
                  Text('${g['monthlyShare']} $cur/${ar ? 'شهر' : 'mo'}', style: const TextStyle(color: MizanColors.gold, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          )),
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(ar ? 'إضافة جمعية جديدة' : 'Add New Gam\'eya', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                TextField(controller: _gmNameCtrl, decoration: InputDecoration(labelText: ar ? 'اسم الجمعية' : 'Gam\'eya Name')),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: TextField(controller: _gmShareCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: ar ? 'القسط الشهري' : 'Monthly Share'))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: _gmMembersCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: ar ? 'عدد الأفراد' : 'Members'))),
                  ],
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.calendar_today_rounded, size: 16),
                  label: Text(_payoutDate == null ? (ar ? 'اختر تاريخ قبض دورك' : 'Pick Payout Date') : '${ar ? 'تاريخ القبض' : 'Payout Date'}: ${_payoutDate!.toIso8601String().substring(0, 10)}'),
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
                  child: Text(ar ? 'حفظ الجمعية' : 'Save Gam\'eya', style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
