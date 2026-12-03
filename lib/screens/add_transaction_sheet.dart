import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../core/models/mizan_state.dart';
import '../core/services/mizan_backend.dart';
import '../core/theme/mizan_theme.dart';

class AddTransactionSheet extends StatefulWidget {
  final bool isAr;
  final bool isPlus;
  final String currency;
  final List<Map<String, dynamic>> wallets;
  final Map<String, dynamic> globalSettings;
  final Future<void> Function({required String type, required double amount, required String category, required String notes, required String walletId}) onSave;
  final VoidCallback onRequirePlus;
  final bool startInAiTab;

  const AddTransactionSheet({
    super.key,
    required this.isAr,
    required this.isPlus,
    required this.currency,
    required this.wallets,
    required this.globalSettings,
    required this.onSave,
    required this.onRequirePlus,
    this.startInAiTab = false,
  });

  @override
  State<AddTransactionSheet> createState() => _AddTransactionSheetState();
}

class _AddTransactionSheetState extends State<AddTransactionSheet> {
  late bool _aiTab;
  String _type = 'expense';
  String _cat = 'أكل وشرب';
  late String _walletId;
  final _amtCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _aiTextCtrl = TextEditingController();

  final SpeechToText _speech = SpeechToText();
  bool _listening = false;
  bool _aiBusy = false;
  Map<String, dynamic>? _pendingAi;

  static const _cats = ['أكل وشرب', 'قهوة', 'مواصلات', 'مشتريات البيت', 'فواتير', 'صحة', 'تسوق', 'مرتب شهري', 'أخرى'];

  @override
  void initState() {
    super.initState();
    _aiTab = widget.startInAiTab;
    _walletId = widget.wallets.isNotEmpty ? '${widget.wallets.first['id']}' : 'w_cash';
  }

  Future<void> _toggleVoice() async {
    if (!widget.isPlus) { Navigator.pop(context); widget.onRequirePlus(); return; }
    if (!MizanState.isFeatureOn(widget.globalSettings, 'voice_entry')) return;

    if (_listening) {
      await _speech.stop();
      setState(() => _listening = false);
      return;
    }
    try {
      final ok = await _speech.initialize();
      if (!ok) return;
      setState(() => _listening = true);
      await _speech.listen(
        localeId: widget.isAr ? 'ar_EG' : 'en_US',
        onResult: (res) {
          setState(() => _aiTextCtrl.text = res.recognizedWords);
        },
      );
    } catch (_) {
      setState(() => _listening = false);
    }
  }

  Future<void> _runAiParse({String? imageBase64}) async {
    if (!widget.isPlus) { Navigator.pop(context); widget.onRequirePlus(); return; }
    if (_aiTextCtrl.text.trim().isEmpty && imageBase64 == null) return;
    setState(() => _aiBusy = true);
    final parsed = await MizanBackend.parseAiEntry(
      text: _aiTextCtrl.text.trim(),
      imageBase64: imageBase64,
      lang: widget.isAr ? 'ar' : 'en',
    );
    if (mounted) {
      setState(() {
        _aiBusy = false;
        _pendingAi = parsed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = widget.isAr;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canVoice = MizanState.isFeatureOn(widget.globalSettings, 'voice_entry');
    final canOcr = MizanState.isFeatureOn(widget.globalSettings, 'receipt_ocr');

    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.of(context).viewInsets.bottom + 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4)))),
              const SizedBox(height: 14),
              // Dual Tab Header: Manual vs AI Smart Entry
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(color: isDark ? MizanColors.charcoal : MizanColors.lightBg, borderRadius: BorderRadius.circular(14)),
                child: Row(
                  children: [
                    _tabBtn(ar ? 'إدخال يدوي' : 'Manual', !_aiTab, () => setState(() => _aiTab = false)),
                    _tabBtn(ar ? 'ذكي AI (صوت/فاتورة)' : 'Smart AI', _aiTab, () {
                      if (!widget.isPlus) {
                        Navigator.pop(context);
                        widget.onRequirePlus();
                        return;
                      }
                      setState(() => _aiTab = true);
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              if (!_aiTab) ...[
                // Expense / Income switch
                Row(
                  children: [
                    _typePill(ar ? 'مصروف' : 'Expense', _type == 'expense', MizanColors.danger, () => setState(() => _type = 'expense')),
                    const SizedBox(width: 8),
                    _typePill(ar ? 'دخل' : 'Income', _type == 'income', MizanColors.emerald, () => setState(() => _type = 'income')),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _amtCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
                  decoration: InputDecoration(hintText: '0.00', suffixText: widget.currency),
                ),
                const SizedBox(height: 12),
                if (widget.wallets.length > 1) ...[
                  DropdownButtonFormField<String>(
                    value: _walletId,
                    items: widget.wallets.map((w) => DropdownMenuItem(value: '${w['id']}', child: Text('${w['name']} (${w['balance']} ${widget.currency})', style: const TextStyle(fontSize: 13)))).toList(),
                    onChanged: (v) => setState(() => _walletId = v ?? _walletId),
                    decoration: InputDecoration(labelText: ar ? 'المحفظة' : 'Wallet'),
                  ),
                  const SizedBox(height: 12),
                ],
                Wrap(
                  spacing: 6, runSpacing: 6,
                  children: _cats.map((c) => ChoiceChip(
                    label: Text(c, style: const TextStyle(fontSize: 11)),
                    selected: _cat == c,
                    selectedColor: MizanColors.emeraldSoft,
                    onSelected: (_) => setState(() => _cat = c),
                  )).toList(),
                ),
                const SizedBox(height: 12),
                TextField(controller: _noteCtrl, decoration: InputDecoration(hintText: ar ? 'ملاحظة (مثال: قهوة الصبح)' : 'Note')),
                const SizedBox(height: 16),
                SizedBox(
                  height: 50,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                    onPressed: () async {
                      final amt = double.tryParse(_amtCtrl.text) ?? 0;
                      if (amt <= 0) return;
                      await widget.onSave(type: _type, amount: amt, category: _cat, notes: _noteCtrl.text.trim().isEmpty ? _cat : _noteCtrl.text.trim(), walletId: _walletId);
                      if (context.mounted) Navigator.pop(context);
                    },
                    child: Text(_type == 'income' ? (ar ? 'تسجيل الدخل' : 'Save Income') : (ar ? 'تسجيل المصروف' : 'Save Expense'), style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ] else ...[
                Text(ar ? 'اكتب أو اتكلم بطبيعتك (مثال: دفعت 150 جنيه غدا و 50 مواصلات)' : 'Type or speak naturally (e.g. Spent 150 on lunch)', style: const TextStyle(fontSize: 12, color: MizanColors.mutedDark)),
                const SizedBox(height: 10),
                TextField(
                  controller: _aiTextCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: ar ? 'صرفت 85 جنيه قهوة من الكاش...' : 'Spent 85 on coffee...',
                    suffixIcon: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (canVoice)
                          IconButton(
                            icon: Icon(_listening ? Icons.mic_rounded : Icons.mic_none_rounded, color: _listening ? MizanColors.danger : MizanColors.emerald),
                            onPressed: _toggleVoice,
                          ),
                        if (canOcr)
                          IconButton(
                            icon: const Icon(Icons.camera_alt_outlined, color: MizanColors.royalBlue),
                            onPressed: () async {
                              final img = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 70);
                              if (img == null) return;
                              final b64 = base64Encode(await img.readAsBytes());
                              await _runAiParse(imageBase64: b64);
                            },
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: MizanColors.royalBlue, foregroundColor: Colors.white, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                    onPressed: _aiBusy ? null : () => _runAiParse(),
                    icon: _aiBusy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.auto_awesome_rounded, size: 18),
                    label: Text(ar ? 'تحليل بالذكاء الاصطناعي' : 'Parse with AI', style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
                if (_pendingAi != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: MizanColors.emeraldSoft.withOpacity(0.5), borderRadius: BorderRadius.circular(16), border: Border.all(color: MizanColors.emerald.withOpacity(0.5))),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(ar ? 'مراجعة قبل الحفظ:' : 'Review before saving:', style: const TextStyle(fontSize: 11, color: MizanColors.emerald, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        Text('${_pendingAi!['note'] ?? _pendingAi!['category']} — ${_pendingAi!['amount']} ${widget.currency}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal),
                            onPressed: () async {
                              final amt = (num.tryParse('${_pendingAi!['amount'] ?? 0}') ?? 0).toDouble();
                              if (amt <= 0) return;
                              await widget.onSave(
                                type: _pendingAi!['type'] == 'income' ? 'income' : 'expense',
                                amount: amt,
                                category: '${_pendingAi!['category'] ?? 'أخرى'}',
                                notes: '${_pendingAi!['note'] ?? _pendingAi!['category'] ?? ''}',
                                walletId: _walletId,
                              );
                              if (context.mounted) Navigator.pop(context);
                            },
                            child: Text(ar ? 'تأكيد وحفظ ✓' : 'Confirm & Save ✓', style: const TextStyle(fontWeight: FontWeight.w700)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _tabBtn(String label, bool active, VoidCallback onTap) => Expanded(
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(color: active ? MizanColors.darkSurface2 : Colors.transparent, borderRadius: BorderRadius.circular(10)),
        alignment: Alignment.center,
        child: Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: active ? Colors.white : MizanColors.mutedDark)),
      ),
    ),
  );

  Widget _typePill(String label, bool active, Color color, VoidCallback onTap) => Expanded(
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(color: active ? color.withOpacity(0.16) : Colors.transparent, borderRadius: BorderRadius.circular(12), border: Border.all(color: active ? color : MizanColors.darkBorder)),
        alignment: Alignment.center,
        child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: active ? color : MizanColors.mutedDark)),
      ),
    ),
  );
}
