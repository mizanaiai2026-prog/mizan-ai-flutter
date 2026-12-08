import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  final Future<void> Function({
    required String type,
    required double amount,
    required String category,
    required String notes,
    required String walletId,
  }) onSave;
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
  String _expr = '';
  final _noteCtrl = TextEditingController();
  final _aiTextCtrl = TextEditingController();

  final SpeechToText _speech = SpeechToText();
  bool _listening = false;
  bool _aiBusy = false;
  Map<String, dynamic>? _pendingAi;

  static const _cats = [
    'أكل وشرب',
    'قهوة',
    'مواصلات',
    'مشتريات البيت',
    'فواتير',
    'صحة',
    'تسوق',
    'مرتب شهري',
    'أخرى',
  ];

  @override
  void initState() {
    super.initState();
    _aiTab = widget.startInAiTab;
    _walletId = widget.wallets.isNotEmpty ? '${widget.wallets.first['id']}' : 'w_cash';
  }

  /// Evaluates simple arithmetic expressions (`120+45`, `300-50`, `25*4`, `500/2`) safely
  double _evalExpression(String raw) {
    final cleaned = raw
        .replaceAll('×', '*')
        .replaceAll('÷', '/')
        .replaceAll('−', '-')
        .replaceAll(' ', '');
    if (cleaned.isEmpty) return 0.0;
    try {
      // Split addition/subtraction after evaluating multiplication/division
      final addParts = <String>[];
      final ops = <String>[];
      final buf = StringBuffer();
      for (int i = 0; i < cleaned.length; i++) {
        final ch = cleaned[i];
        if ((ch == '+' || ch == '-') && i > 0) {
          addParts.add(buf.toString());
          ops.add(ch);
          buf.clear();
        } else {
          buf.write(ch);
        }
      }
      if (buf.isNotEmpty) addParts.add(buf.toString());
      if (addParts.isEmpty) return 0.0;

      double evalMulDiv(String part) {
        final tokens = RegExp(r'(\d+(?:\.\d+)?)|([*/])')
            .allMatches(part)
            .map((m) => m.group(0)!)
            .toList();
        if (tokens.isEmpty) return 0.0;
        double acc = double.tryParse(tokens.first) ?? 0.0;
        for (int j = 1; j + 1 < tokens.length; j += 2) {
          final op = tokens[j];
          final nextVal = double.tryParse(tokens[j + 1]) ?? 0.0;
          if (op == '*') acc *= nextVal;
          if (op == '/' && nextVal != 0) acc /= nextVal;
        }
        return acc;
      }

      double total = evalMulDiv(addParts.first);
      for (int k = 0; k < ops.length && k + 1 < addParts.length; k++) {
        final rhs = evalMulDiv(addParts[k + 1]);
        if (ops[k] == '+') total += rhs;
        if (ops[k] == '-') total -= rhs;
      }
      return total.isFinite && total > 0 ? total : 0.0;
    } catch (_) {
      return double.tryParse(cleaned) ?? 0.0;
    }
  }

  void _onCalcKey(String key) {
    HapticFeedback.selectionClick();
    setState(() {
      if (key == 'C') {
        _expr = '';
      } else if (key == '⌫') {
        if (_expr.isNotEmpty) _expr = _expr.substring(0, _expr.length - 1);
      } else if (key == '=') {
        final v = _evalExpression(_expr);
        _expr = v <= 0 ? '' : (v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2));
      } else {
        const operators = {'+', '−', '×', '÷'};
        if (operators.contains(key)) {
          if (_expr.isEmpty) return;
          if (operators.contains(_expr[_expr.length - 1])) {
            _expr = _expr.substring(0, _expr.length - 1) + key;
            return;
          }
        }
        if (_expr.length < 16) _expr += key;
      }
    });
  }

  Future<void> _toggleVoice() async {
    if (!widget.isPlus) {
      Navigator.pop(context);
      widget.onRequirePlus();
      return;
    }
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
    if (!widget.isPlus) {
      Navigator.pop(context);
      widget.onRequirePlus();
      return;
    }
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
    final evaluatedAmt = _evalExpression(_expr);
    final hasOperator = _expr.contains('+') || _expr.contains('−') || _expr.contains('×') || _expr.contains('÷');

    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: Padding(
        padding: EdgeInsets.fromLTRB(18, 10, 18, MediaQuery.of(context).viewInsets.bottom + 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: MizanColors.muted(context).withOpacity(0.35),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Dual Tab Header: Manual Calculator vs Smart AI Entry
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: isDark ? MizanColors.charcoal : MizanColors.lightBg,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    _tabBtn(ar ? 'آلة حاسبة يدوية' : 'Manual Numpad', !_aiTab, () => setState(() => _aiTab = false)),
                    _tabBtn(ar ? 'ذكي AI (صوت / فاتورة)' : 'Smart AI (Voice / OCR)', _aiTab, () {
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
              const SizedBox(height: 14),

              if (!_aiTab) ...[
                // Expense / Income switch
                Row(
                  children: [
                    _typePill(
                      ar ? 'مصروف −' : 'Expense −',
                      _type == 'expense',
                      MizanColors.danger,
                      () => setState(() => _type = 'expense'),
                    ),
                    const SizedBox(width: 10),
                    _typePill(
                      ar ? 'دخل +' : 'Income +',
                      _type == 'income',
                      MizanColors.emerald,
                      () => setState(() => _type = 'income'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Big Expression & Live Calculated Amount Display
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isDark
                          ? [MizanColors.darkSurface2, MizanColors.charcoal]
                          : [const Color(0xFFEFF4FF), Colors.white],
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    ),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: MizanColors.royalBlue.withOpacity(0.28),
                    ),
                  ),
                  child: Column(
                    children: [
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Flexible(
                              child: Text(
                                _expr.isEmpty ? '0' : _expr,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 34,
                                  fontWeight: FontWeight.w800,
                                  color: _expr.isEmpty
                                      ? MizanColors.muted(context)
                                      : (_type == 'income' ? MizanColors.emerald : MizanColors.fg(context)),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              widget.currency,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: MizanColors.royalBlue,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (hasOperator && evaluatedAmt > 0) ...[
                        const SizedBox(height: 4),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            '= ${evaluatedAmt.toStringAsFixed(evaluatedAmt == evaluatedAmt.roundToDouble() ? 0 : 2)} ${widget.currency}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: MizanColors.royalBlue,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Horizontal Category Chips
                SizedBox(
                  height: 38,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: _cats.map((c) {
                      final active = _cat == c;
                      return Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ChoiceChip(
                          label: Text(
                            MizanState.tCat(c, ar),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: active ? Colors.white : null,
                            ),
                          ),
                          selected: active,
                          selectedColor: MizanColors.royalBlue,
                          onSelected: (_) => setState(() => _cat = c),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 10),

                // Wallet & Optional Note Row
                Row(
                  children: [
                    if (widget.wallets.length > 1) ...[
                      Expanded(
                        flex: 4,
                        child: DropdownButtonFormField<String>(
                          value: _walletId,
                          isExpanded: true,
                          items: widget.wallets
                              .map(
                                (w) => DropdownMenuItem(
                                  value: '${w['id']}',
                                  child: Text(
                                    MizanState.tWallet('${w['name']}', ar),
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) => setState(() => _walletId = v ?? _walletId),
                          decoration: const InputDecoration(
                            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      flex: 6,
                      child: TextField(
                        controller: _noteCtrl,
                        style: const TextStyle(fontSize: 12.5),
                        decoration: InputDecoration(
                          hintText: ar ? 'ملاحظة سريعة (اختياري)...' : 'Quick note (optional)...',
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Built-in 4x4 Calculator Numpad (Screen 29)
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: 4,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 1.75,
                    children: [
                      '7', '8', '9', '÷',
                      '4', '5', '6', '×',
                      '1', '2', '3', '−',
                      '.', '0', '⌫', '+',
                    ].map((k) {
                      final isOp = {'÷', '×', '−', '+'}.contains(k);
                      final isDel = k == '⌫';
                      return Material(
                        color: isOp
                            ? MizanColors.royalBlue.withOpacity(0.14)
                            : isDel
                                ? MizanColors.danger.withOpacity(0.12)
                                : (isDark ? MizanColors.charcoal : MizanColors.lightBg),
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => _onCalcKey(k),
                          onLongPress: isDel ? () => _onCalcKey('C') : null,
                          child: Center(
                            child: Text(
                              k,
                              style: TextStyle(
                                fontSize: isOp ? 20 : 18,
                                fontWeight: FontWeight.w800,
                                color: isOp
                                    ? MizanColors.royalBlue
                                    : isDel
                                        ? MizanColors.danger
                                        : MizanColors.fg(context),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 14),

                // Save CTA Button
                SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _type == 'income' ? MizanColors.emerald : MizanColors.royalBlue,
                      foregroundColor: Colors.white,
                      elevation: 2,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    ),
                    onPressed: evaluatedAmt <= 0
                        ? null
                        : () async {
                            await widget.onSave(
                              type: _type,
                              amount: double.parse(evaluatedAmt.toStringAsFixed(2)),
                              category: _cat,
                              notes: _noteCtrl.text.trim().isEmpty
                                  ? MizanState.tCat(_cat, ar)
                                  : _noteCtrl.text.trim(),
                              walletId: _walletId,
                            );
                            if (context.mounted) Navigator.pop(context);
                          },
                    child: Text(
                      _type == 'income'
                          ? (ar ? 'حفظ الدخل ✓' : 'Save Income ✓')
                          : (ar ? 'حفظ المصروف ✓' : 'Save Expense ✓'),
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ] else ...[
                // Smart AI Voice & Camera OCR Entry (Screens 03 & 41)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [MizanColors.royalBlueDark, MizanColors.royalBlue],
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    ),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Column(
                    children: [
                      Text(
                        ar
                            ? 'اتكلم بصوتك أو صوّر الفاتورة أو اكتب جملة تلقائية'
                            : 'Speak naturally, snap a receipt, or type a quick phrase',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (canVoice)
                            Expanded(
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _listening ? MizanColors.danger : Colors.white,
                                  foregroundColor: _listening ? Colors.white : MizanColors.royalBlueDark,
                                  minimumSize: const Size.fromHeight(46),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                ),
                                onPressed: _toggleVoice,
                                icon: Icon(_listening ? Icons.graphic_eq_rounded : Icons.mic_rounded, size: 20),
                                label: Text(
                                  _listening
                                      ? (ar ? 'جارٍ الاستماع...' : 'Listening...')
                                      : (ar ? 'تسجيل صوتي' : 'Voice Input'),
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                                ),
                              ),
                            ),
                          if (canVoice && canOcr) const SizedBox(width: 10),
                          if (canOcr)
                            Expanded(
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white.withOpacity(0.18),
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  minimumSize: const Size.fromHeight(46),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    side: const BorderSide(color: Colors.white38),
                                  ),
                                ),
                                onPressed: () async {
                                  final img = await ImagePicker().pickImage(
                                    source: ImageSource.camera,
                                    imageQuality: 70,
                                  );
                                  if (img == null) return;
                                  final b64 = base64Encode(await img.readAsBytes());
                                  await _runAiParse(imageBase64: b64);
                                },
                                icon: const Icon(Icons.document_scanner_rounded, size: 19),
                                label: Text(
                                  ar ? 'مسح فاتورة OCR' : 'Scan Receipt',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _aiTextCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: ar
                        ? 'مثال: صرفت 145 جنيه غدا وقهوة من الكاش...'
                        : 'e.g. Spent 145 on lunch and coffee...',
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 50,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: MizanColors.royalBlue,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: _aiBusy ? null : () => _runAiParse(),
                    icon: _aiBusy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.auto_awesome_rounded, size: 19),
                    label: Text(
                      ar ? 'تحليل المعاملة بالذكاء الاصطناعي' : 'Analyze with Mizan AI',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                if (_pendingAi != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: MizanColors.emerald.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: MizanColors.emerald.withOpacity(0.45)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ar ? 'تم استخراج المعاملة بنجاح — راجع واحفظ:' : 'Extracted Transaction — Review & Save:',
                          style: const TextStyle(fontSize: 11, color: MizanColors.emerald, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${_pendingAi!['note'] ?? _pendingAi!['category']} — ${_pendingAi!['amount']} ${widget.currency}',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          height: 46,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: MizanColors.emerald,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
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
                            child: Text(
                              ar ? 'تأكيد وحفظ في حسابي ✓' : 'Confirm & Save ✓',
                              style: const TextStyle(fontWeight: FontWeight.w800),
                            ),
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
            decoration: BoxDecoration(
              color: active ? MizanColors.royalBlue : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: active ? Colors.white : MizanColors.muted(context),
              ),
            ),
          ),
        ),
      );

  Widget _typePill(String label, bool active, Color color, VoidCallback onTap) => Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: active ? color.withOpacity(0.14) : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: active ? color : MizanColors.border(context), width: active ? 1.5 : 1),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: active ? color : MizanColors.muted(context),
              ),
            ),
          ),
        ),
      );
}
