import 'package:flutter/material.dart';
import '../core/models/mizan_state.dart';
import '../core/theme/mizan_theme.dart';
import '../widgets/mizan_badges.dart';
import 'finance_screens.dart';

/// 1. GOLD & FX PORTFOLIO TRACKER (PLUS)
class AssetsPortfolioScreen extends StatefulWidget {
  final Map<String, dynamic> data;
  final bool isPlus;
  final VoidCallback onRequirePlus;
  final Future<void> Function(Map<String, dynamic>) onSave;

  const AssetsPortfolioScreen({
    super.key,
    required this.data,
    required this.isPlus,
    required this.onRequirePlus,
    required this.onSave,
  });

  @override
  State<AssetsPortfolioScreen> createState() => _AssetsPortfolioScreenState();
}

class _AssetsPortfolioScreenState extends State<AssetsPortfolioScreen> {
  String _assetType = 'gold21';
  final _qtyCtrl = TextEditingController();
  final _buyPriceCtrl = TextEditingController();

  String _label(String type) {
    switch (type) {
      case 'gold21': return 'ذهب عيار 21 (جرام)';
      case 'gold24': return 'ذهب عيار 24 (جرام)';
      case 'usd': return 'دولار أمريكي (USD)';
      default: return 'يورو (EUR)';
    }
  }

  @override
  Widget build(BuildContext context) {
    final assets = List<Map<String, dynamic>>.from(widget.data['assetsPortfolio'] ?? []);
    final summary = MizanState.portfolioSummary(widget.data);
    final profit = summary['profit'] ?? 0;

    return SubPageShell(
      title: 'محفظة الذهب والعملات',
      child: !widget.isPlus
          ? Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(width: 68, height: 68, decoration: BoxDecoration(color: MizanColors.goldBg, borderRadius: BorderRadius.circular(20)), child: const Icon(Icons.layers_rounded, color: MizanColors.gold, size: 32)),
                  const SizedBox(height: 16),
                  const Text('تتبع أصولك من الذهب والعملات لحظياً', textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  const Text('سجّل جرامات الذهب والدولار واليورو واحسب قيمتها والربح والخسارة تلقائياً من أسعار نبض السوق المباشرة. ميزة حصرية لباقة Mizan Plus.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: MizanColors.mutedDark, height: 1.6)),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity, height: 50,
                    child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: MizanColors.gold, foregroundColor: MizanColors.charcoal, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))), onPressed: widget.onRequirePlus, child: const Text('اكتشف Mizan Plus', style: TextStyle(fontWeight: FontWeight.w700))),
                  ),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [MizanColors.heroTop, MizanColors.heroBottom]),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: MizanColors.gold.withOpacity(0.45)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('القيمة الحالية لأصولك', style: TextStyle(fontSize: 12, color: MizanColors.gold)),
                      const SizedBox(height: 6),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text('${(summary['currentValue'] ?? 0).toStringAsFixed(0)} EGP', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: Colors.white)),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'صافي الربح / الخسارة: ${profit >= 0 ? '+' : ''}${profit.toStringAsFixed(0)} EGP',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: profit >= 0 ? MizanColors.emerald : MizanColors.danger),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                ...assets.map((a) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: mizanCard(
                    context,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_label('${a['type']}'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                            Text('الكمية: ${a['qty']} · سعر الشراء: ${a['buyPrice']} EGP', style: const TextStyle(fontSize: 11, color: MizanColors.mutedDark)),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, color: MizanColors.danger, size: 20),
                          onPressed: () async {
                            final next = Map<String, dynamic>.from(widget.data);
                            final list = List<Map<String, dynamic>>.from(next['assetsPortfolio'] ?? [])..removeWhere((x) => x['id'] == a['id']);
                            next['assetsPortfolio'] = list;
                            await widget.onSave(next);
                            if (mounted) setState(() {});
                          },
                        ),
                      ],
                    ),
                  ),
                )),
                const SizedBox(height: 8),
                mizanCard(
                  context,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('إضافة أصل جديد (ذهب / عملة)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        value: _assetType,
                        items: const [
                          DropdownMenuItem(value: 'gold21', child: Text('ذهب عيار 21 (بالجرام)')),
                          DropdownMenuItem(value: 'gold24', child: Text('ذهب عيار 24 (بالجرام)')),
                          DropdownMenuItem(value: 'usd', child: Text('دولار أمريكي (USD)')),
                          DropdownMenuItem(value: 'eur', child: Text('يورو (EUR)')),
                        ],
                        onChanged: (v) => setState(() => _assetType = v ?? 'gold21'),
                        decoration: const InputDecoration(labelText: 'نوع الأصل'),
                      ),
                      const SizedBox(height: 10),
                      TextField(controller: _qtyCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'الكمية (عدد الجرامات أو العملة)')),
                      const SizedBox(height: 10),
                      TextField(controller: _buyPriceCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'سعر الشراء للوحدة بـ EGP (اختياري)')),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: MizanColors.gold, foregroundColor: MizanColors.charcoal, minimumSize: const Size.fromHeight(46)),
                        onPressed: () async {
                          final qty = double.tryParse(_qtyCtrl.text) ?? 0;
                          if (qty <= 0) return;
                          final next = Map<String, dynamic>.from(widget.data);
                          final list = List<Map<String, dynamic>>.from(next['assetsPortfolio'] ?? []);
                          list.insert(0, {
                            'id': 'as_${DateTime.now().millisecondsSinceEpoch}',
                            'type': _assetType,
                            'qty': qty,
                            'buyPrice': double.tryParse(_buyPriceCtrl.text) ?? 0.0,
                          });
                          next['assetsPortfolio'] = list;
                          await widget.onSave(next);
                          _qtyCtrl.clear(); _buyPriceCtrl.clear();
                          if (mounted) setState(() {});
                        },
                        child: const Text('إضافة للمحفظة', style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

/// 2. QUICK BILL SPLIT -> AUTO-ADD TO DEBTS
class BillSplitScreen extends StatefulWidget {
  final Map<String, dynamic> data;
  final Future<void> Function(Map<String, dynamic>) onSave;
  const BillSplitScreen({super.key, required this.data, required this.onSave});

  @override
  State<BillSplitScreen> createState() => _BillSplitScreenState();
}

class _BillSplitScreenState extends State<BillSplitScreen> {
  final _titleCtrl = TextEditingController(text: 'خروجة مع الأصدقاء');
  final _totalCtrl = TextEditingController();
  final _countCtrl = TextEditingController(text: '3');
  final _namesCtrl = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final cur = (widget.data['settings']?['baseCurrency'] ?? 'EGP').toString();
    final total = double.tryParse(_totalCtrl.text) ?? 0;
    final count = (int.tryParse(_countCtrl.text) ?? 2).clamp(2, 30);
    final perPerson = total / count;
    final othersCount = count - 1;

    return SubPageShell(
      title: 'تقسيم الفاتورة (Bill Split)',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('دفعت الفاتورة لأصحابك؟ قسّمها في ثانية', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                TextField(controller: _titleCtrl, decoration: const InputDecoration(labelText: 'وصف الفاتورة (مثال: عشاء / قهوة)')),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextField(controller: _totalCtrl, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: 'إجمالي الفاتورة ($cur)'))),
                    const SizedBox(width: 10),
                    Expanded(child: TextField(controller: _countCtrl, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'عدد الأشخاص (شامل أنت)'))),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(controller: _namesCtrl, decoration: const InputDecoration(labelText: 'أسماء الأصدقاء مفصولة بفاصلة (اختياري)')),
              ],
            ),
          ),
          const SizedBox(height: 14),
          mizanCard(
            context,
            borderColor: MizanColors.emerald.withOpacity(0.45),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('نصيب كل فرد:', style: TextStyle(fontSize: 12, color: MizanColors.mutedDark)),
                const SizedBox(height: 4),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text('${perPerson.toStringAsFixed(2)} $cur', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: MizanColors.emerald)),
                ),
                const SizedBox(height: 6),
                Text('سيتم تسجيل $othersCount مستحقات (فلوس ليك) تلقائياً في قسم الديون.', style: const TextStyle(fontSize: 11.5, color: MizanColors.mutedDark)),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal, minimumSize: const Size.fromHeight(48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  icon: const Icon(Icons.send_rounded, size: 18),
                  label: const Text('ترحيل نصيب الأصدقاء إلى الديون ✓', style: TextStyle(fontWeight: FontWeight.w700)),
                  onPressed: total <= 0 ? null : () async {
                    final names = _namesCtrl.text.split(RegExp(r'[,،]')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
                    final next = Map<String, dynamic>.from(widget.data);
                    final debts = List<Map<String, dynamic>>.from(next['debts'] ?? []);
                    for (int i = 0; i < othersCount; i++) {
                      final friendName = i < names.length ? names[i] : 'صديق ${i + 1} (${_titleCtrl.text.trim()})';
                      debts.insert(0, {
                        'id': 'db_${DateTime.now().millisecondsSinceEpoch}_$i',
                        'person': friendName,
                        'amount': double.parse(perPerson.toStringAsFixed(2)),
                        'paidAmount': 0,
                        'direction': 'owed_to_me',
                        'settled': false,
                      });
                    }
                    next['debts'] = debts;
                    await widget.onSave(next);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم ترحيل $othersCount مستحقات لقسم الديون بنجاح ✓')));
                      Navigator.pop(context);
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
