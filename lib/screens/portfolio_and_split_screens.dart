import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../core/models/mizan_state.dart';
import '../core/services/mizan_backend.dart';
import '../core/theme/mizan_theme.dart';
import '../widgets/mizan_badges.dart';
import 'finance_screens.dart';

class AssetsPortfolioScreen extends StatefulWidget {
  final bool isAr;
  final Map<String, dynamic> data;
  final bool isPlus;
  final VoidCallback onRequirePlus;
  final Future<void> Function(Map<String, dynamic>) onSave;

  const AssetsPortfolioScreen({
    super.key,
    required this.isAr,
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

  String _label(String type, bool ar) {
    switch (type) {
      case 'gold21': return ar ? 'ذهب عيار 21 (جرام)' : 'Gold 21K (g)';
      case 'gold24': return ar ? 'ذهب عيار 24 (جرام)' : 'Gold 24K (g)';
      case 'usd': return ar ? 'دولار أمريكي (USD)' : 'US Dollar (USD)';
      default: return ar ? 'يورو (EUR)' : 'Euro (EUR)';
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = widget.isAr;
    final assets = List<Map<String, dynamic>>.from(widget.data['assetsPortfolio'] ?? []);
    final summary = MizanState.portfolioSummary(widget.data);
    final profit = summary['profit'] ?? 0;

    return SubPageShell(
      isAr: ar,
      title: ar ? 'محفظة الذهب والعملات' : 'Gold & FX Portfolio',
      child: !widget.isPlus
          ? Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(width: 68, height: 68, decoration: BoxDecoration(color: MizanColors.goldBg, borderRadius: BorderRadius.circular(20)), child: const Icon(Icons.layers_rounded, color: MizanColors.gold, size: 32)),
                  const SizedBox(height: 16),
                  Text(ar ? 'تتبع أصولك من الذهب والعملات لحظياً' : 'Track Your Gold & FX Live', textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Text(ar ? 'سجّل جرامات الذهب والدولار واليورو واحسب قيمتها والربح والخسارة تلقائياً. ميزة حصرية لباقة Plus.' : 'Log your gold grams and foreign currencies to track live market value & profit. Exclusive to Mizan Plus.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: MizanColors.muted(context), height: 1.6)),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity, height: 50,
                    child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: MizanColors.gold, foregroundColor: MizanColors.charcoal, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))), onPressed: widget.onRequirePlus, child: Text(ar ? 'اكتشف Mizan Plus' : 'Explore Mizan Plus', style: const TextStyle(fontWeight: FontWeight.w700))),
                  ),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(gradient: const LinearGradient(colors: [MizanColors.heroTop, MizanColors.heroBottom]), borderRadius: BorderRadius.circular(22), border: Border.all(color: MizanColors.gold.withOpacity(0.45))),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(ar ? 'القيمة الحالية لأصولك' : 'Current Portfolio Value', style: const TextStyle(fontSize: 12, color: MizanColors.gold)),
                      const SizedBox(height: 6),
                      Directionality(textDirection: TextDirection.ltr, child: Text('${(summary['currentValue'] ?? 0).toStringAsFixed(0)} EGP', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: Colors.white))),
                      const SizedBox(height: 6),
                      Text('${ar ? 'صافي الربح / الخسارة' : 'Net Profit / Loss'}: ${profit >= 0 ? '+' : ''}${profit.toStringAsFixed(0)} EGP', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: profit >= 0 ? MizanColors.emerald : MizanColors.danger)),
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
                            Text(_label('${a['type']}', ar), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                            Text('${ar ? 'الكمية' : 'Qty'}: ${a['qty']} · ${ar ? 'سعر الشراء' : 'Buy Price'}: ${a['buyPrice']} EGP', style: TextStyle(fontSize: 11, color: MizanColors.muted(context))),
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
                mizanCard(
                  context,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(ar ? 'إضافة أصل جديد' : 'Add Asset', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        value: _assetType,
                        items: [
                          DropdownMenuItem(value: 'gold21', child: Text(_label('gold21', ar))),
                          DropdownMenuItem(value: 'gold24', child: Text(_label('gold24', ar))),
                          DropdownMenuItem(value: 'usd', child: Text(_label('usd', ar))),
                          DropdownMenuItem(value: 'eur', child: Text(_label('eur', ar))),
                        ],
                        onChanged: (v) => setState(() => _assetType = v ?? 'gold21'),
                        decoration: InputDecoration(labelText: ar ? 'نوع الأصل' : 'Asset Type'),
                      ),
                      const SizedBox(height: 10),
                      TextField(controller: _qtyCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: ar ? 'الكمية' : 'Quantity')),
                      const SizedBox(height: 10),
                      TextField(controller: _buyPriceCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: ar ? 'سعر الشراء للوحدة (اختياري)' : 'Buy Price per Unit (Optional)')),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: MizanColors.gold, foregroundColor: MizanColors.charcoal, minimumSize: const Size.fromHeight(46)),
                        onPressed: () async {
                          final qty = double.tryParse(_qtyCtrl.text) ?? 0;
                          if (qty <= 0) return;
                          final next = Map<String, dynamic>.from(widget.data);
                          final list = List<Map<String, dynamic>>.from(next['assetsPortfolio'] ?? []);
                          list.insert(0, {'id': 'as_${DateTime.now().millisecondsSinceEpoch}', 'type': _assetType, 'qty': qty, 'buyPrice': double.tryParse(_buyPriceCtrl.text) ?? 0.0});
                          next['assetsPortfolio'] = list;
                          await widget.onSave(next);
                          _qtyCtrl.clear(); _buyPriceCtrl.clear();
                          if (mounted) setState(() {});
                        },
                        child: Text(ar ? 'إضافة للمحفظة' : 'Add to Portfolio', style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

/// 2. QUICK BILL SPLIT WITH RECEIPT IMAGE SCAN (OCR)
class BillSplitScreen extends StatefulWidget {
  final bool isAr;
  final Map<String, dynamic> data;
  final Future<void> Function(Map<String, dynamic>) onSave;
  const BillSplitScreen({super.key, required this.isAr, required this.data, required this.onSave});

  @override
  State<BillSplitScreen> createState() => _BillSplitScreenState();
}

class _BillSplitScreenState extends State<BillSplitScreen> {
  late TextEditingController _titleCtrl;
  final _totalCtrl = TextEditingController();
  final _countCtrl = TextEditingController(text: '3');
  final _namesCtrl = TextEditingController();
  bool _scanning = false;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.isAr ? 'خروجة مع الأصدقاء' : 'Outing with Friends');
  }

  Future<void> _scanReceiptForSplit() async {
    final img = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 70);
    if (img == null) return;
    setState(() => _scanning = true);
    final b64 = base64Encode(await img.readAsBytes());
    final parsed = await MizanBackend.parseAiEntry(imageBase64: b64, lang: widget.isAr ? 'ar' : 'en');
    if (mounted) {
      setState(() {
        _scanning = false;
        if (parsed != null) {
          if (parsed['amount'] != null) _totalCtrl.text = '${parsed['amount']}';
          if (parsed['note'] != null && '${parsed['note']}'.isNotEmpty) _titleCtrl.text = '${parsed['note']}';
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(parsed != null ? (widget.isAr ? 'تم مسح الفاتورة واستخراج الإجمالي تلقائياً ✓' : 'Receipt scanned & total filled ✓') : (widget.isAr ? 'لم يتم التعرف على الرقم — أدخله يدوياً' : 'Could not read total — please enter manually'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = widget.isAr;
    final cur = (widget.data['settings']?['baseCurrency'] ?? 'EGP').toString();
    final total = double.tryParse(_totalCtrl.text) ?? 0;
    final count = (int.tryParse(_countCtrl.text) ?? 2).clamp(2, 30);
    final perPerson = total / count;
    final othersCount = count - 1;

    return SubPageShell(
      isAr: ar,
      title: ar ? 'تقسيم الفاتورة (Bill Split)' : 'Quick Bill Split',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Receipt Scan Button
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: MizanColors.royalBlue, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
            icon: _scanning ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.document_scanner_outlined),
            label: Text(ar ? 'مسح صورة الفاتورة تلقائياً (AI OCR)' : 'Scan Receipt Photo Automatically (AI OCR)', style: const TextStyle(fontWeight: FontWeight.w700)),
            onPressed: _scanning ? null : _scanReceiptForSplit,
          ),
          const SizedBox(height: 14),
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(ar ? 'تفاصيل الفاتورة' : 'Bill Details', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                TextField(controller: _titleCtrl, decoration: InputDecoration(labelText: ar ? 'وصف الفاتورة' : 'Bill Title')),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextField(controller: _totalCtrl, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: ar ? 'إجمالي الفاتورة ($cur)' : 'Total Amount ($cur)'))),
                    const SizedBox(width: 10),
                    Expanded(child: TextField(controller: _countCtrl, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: ar ? 'عدد الأشخاص' : 'People Count'))),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(controller: _namesCtrl, decoration: InputDecoration(labelText: ar ? 'أسماء الأصدقاء بفاصلة (اختياري)' : 'Friend names comma-separated (Optional)')),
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
                Text(ar ? 'نصيب كل فرد:' : 'Per Person Share:', style: TextStyle(fontSize: 12, color: MizanColors.muted(context))),
                const SizedBox(height: 4),
                Directionality(textDirection: TextDirection.ltr, child: Text('${perPerson.toStringAsFixed(2)} $cur', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: MizanColors.emerald))),
                const SizedBox(height: 6),
                Text(ar ? 'سيتم تسجيل $othersCount مستحقات (فلوس ليك) تلقائياً في قسم الديون.' : '$othersCount receivables will be added automatically to Debts.', style: TextStyle(fontSize: 11.5, color: MizanColors.muted(context))),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal, minimumSize: const Size.fromHeight(48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  icon: const Icon(Icons.send_rounded, size: 18),
                  label: Text(ar ? 'ترحيل نصيب الأصدقاء إلى الديون ✓' : 'Add Shares to Debts ✓', style: const TextStyle(fontWeight: FontWeight.w700)),
                  onPressed: total <= 0 ? null : () async {
                    final names = _namesCtrl.text.split(RegExp(r'[,،]')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
                    final next = Map<String, dynamic>.from(widget.data);
                    final debts = List<Map<String, dynamic>>.from(next['debts'] ?? []);
                    for (int i = 0; i < othersCount; i++) {
                      final friendName = i < names.length ? names[i] : '${ar ? 'صديق' : 'Friend'} ${i + 1} (${_titleCtrl.text.trim()})';
                      debts.insert(0, {'id': 'db_${DateTime.now().millisecondsSinceEpoch}_$i', 'person': friendName, 'amount': double.parse(perPerson.toStringAsFixed(2)), 'paidAmount': 0, 'direction': 'owed_to_me', 'settled': false});
                    }
                    next['debts'] = debts;
                    await widget.onSave(next);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ar ? 'تم ترحيل $othersCount مستحقات لقسم الديون ✓' : 'Added $othersCount shares to Debts ✓')));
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
