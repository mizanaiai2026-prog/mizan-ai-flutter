import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../core/models/finance_engine.dart';
import '../core/services/cloud_sync_service.dart';
import '../core/theme/app_theme.dart';

/// Dual Quick-Add Bottom Sheet matching Figma Screens 03, 29 & 41 (`39:736` & `8:325`).
class QuickAddTransactionSheet extends StatefulWidget {
  final Map<String, dynamic> state;
  final Map<String, dynamic> remoteSettings;
  final String initialMode; // 'manual' | 'ai' | 'voice' | 'camera'
  final void Function({
    required double amount,
    required String type,
    required String category,
    required String title,
    required String walletId,
    String? note,
  }) onSaveTransaction;

  const QuickAddTransactionSheet({
    super.key,
    required this.state,
    required this.remoteSettings,
    this.initialMode = 'manual',
    required this.onSaveTransaction,
  });

  @override
  State<QuickAddTransactionSheet> createState() =>
      _QuickAddTransactionSheetState();
}

class _QuickAddTransactionSheetState extends State<QuickAddTransactionSheet> {
  late bool _isAiTab;
  String _txType = 'expense'; // 'expense' | 'income'
  String _expression = '';
  late String _selectedCategory;
  late String _selectedWalletId;
  final _noteCtrl = TextEditingController();

  // Smart AI tab state
  final _smartInputCtrl = TextEditingController();
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;
  bool _isParsingAi = false;
  Map<String, dynamic>? _parsedPreview;

  @override
  void initState() {
    super.initState();
    _isAiTab = widget.initialMode != 'manual';
    _selectedCategory = FinanceEngine.expenseCategories.first.labelAr;
    final wallets = (widget.state['wallets'] as List?) ?? const [];
    _selectedWalletId = wallets.isNotEmpty && wallets.first is Map
        ? (wallets.first['id'] ?? 'w_cash').toString()
        : 'w_cash';

    if (widget.initialMode == 'voice') {
      WidgetsBinding.instance.addPostFrameCallback((_) => _toggleVoice());
    } else if (widget.initialMode == 'camera') {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _pickReceipt(ImageSource.camera),
      );
    }
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    _smartInputCtrl.dispose();
    _speech.stop();
    super.dispose();
  }

  double get _evaluatedAmount =>
      FinanceEngine.evaluateMathExpression(_expression) ?? 0.0;

  void _pressKey(String key) {
    setState(() {
      if (key == '⌫') {
        if (_expression.isNotEmpty) {
          _expression = _expression.substring(0, _expression.length - 1);
        }
        return;
      }

      const ops = ['+', '−', '×', '÷'];
      if (ops.contains(key)) {
        if (_expression.isEmpty) return;
        final last = _expression[_expression.length - 1];
        if (ops.contains(last)) {
          _expression =
              '${_expression.substring(0, _expression.length - 1)}$key';
        } else {
          _expression = '$_expression$key';
        }
        return;
      }

      if (key == '.') {
        // Prevent duplicate decimal in the current operand
        final parts = _expression.split(RegExp(r'[+−×÷]'));
        if (parts.isNotEmpty && parts.last.contains('.')) return;
        if (parts.isEmpty || parts.last.isEmpty) {
          _expression = '${_expression}0.';
        } else {
          _expression = '$_expression.';
        }
        return;
      }

      if (_expression.length < 18) {
        _expression = '$_expression$key';
      }
    });
  }

  void _saveManual() {
    final amt = _evaluatedAmount;
    if (amt <= 0) return;
    final isAr = (widget.state['lang'] ?? 'ar') == 'ar';
    final catSpec = _txType == 'income'
        ? FinanceEngine.findCategory('income')
        : FinanceEngine.findCategory(_selectedCategory);
    final customTitle = _noteCtrl.text.trim();
    widget.onSaveTransaction(
      amount: amt,
      type: _txType,
      category: catSpec.labelAr,
      title: customTitle.isNotEmpty ? customTitle : catSpec.label(isAr),
      walletId: _selectedWalletId,
      note: customTitle,
    );
    Navigator.of(context).pop();
  }

  Future<void> _toggleVoice() async {
    final isAr = (widget.state['lang'] ?? 'ar') == 'ar';
    if (!FinanceEngine.isFeatureEnabled(widget.remoteSettings, 'voice_input')) {
      return;
    }
    if (_isListening) {
      await _speech.stop();
      setState(() => _isListening = false);
      if (_smartInputCtrl.text.trim().isNotEmpty) {
        await _analyzeSmartText();
      }
      return;
    }

    try {
      final available = await _speech.initialize();
      if (!available) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'الميكروفون غير متاح حالياً، يمكنك كتابة الجملة مباشرة.'
                  : 'Microphone unavailable. You can type your sentence directly.',
            ),
          ),
        );
        return;
      }
      setState(() => _isListening = true);
      await _speech.listen(
        localeId: isAr ? 'ar_EG' : 'en_US',
        onResult: (res) {
          if (!mounted) return;
          setState(() {
            _smartInputCtrl.text = res.recognizedWords;
          });
          if (res.finalResult) {
            setState(() => _isListening = false);
            _analyzeSmartText();
          }
        },
      );
    } catch (_) {
      if (mounted) setState(() => _isListening = false);
    }
  }

  Future<void> _pickReceipt(ImageSource source) async {
    if (!FinanceEngine.isFeatureEnabled(widget.remoteSettings, 'receipt_ocr')) {
      return;
    }
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 1280,
        imageQuality: 78,
      );
      if (picked == null) return;
      setState(() => _isParsingAi = true);
      final bytes = await picked.readAsBytes();
      final b64 = base64Encode(bytes);
      final isAr = (widget.state['lang'] ?? 'ar') == 'ar';
      final parsed = await CloudSyncService.instance.parseSmartTransaction(
        text: _smartInputCtrl.text.trim(),
        base64Image: b64,
        isAr: isAr,
      );
      if (!mounted) return;
      setState(() {
        _parsedPreview = parsed;
        _isParsingAi = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isParsingAi = false);
    }
  }

  Future<void> _analyzeSmartText() async {
    final txt = _smartInputCtrl.text.trim();
    if (txt.isEmpty) return;
    setState(() => _isParsingAi = true);
    final isAr = (widget.state['lang'] ?? 'ar') == 'ar';
    final parsed = await CloudSyncService.instance.parseSmartTransaction(
      text: txt,
      isAr: isAr,
    );
    if (!mounted) return;
    setState(() {
      _parsedPreview = parsed;
      _isParsingAi = false;
    });
  }

  void _confirmAiParsed() {
    final p = _parsedPreview;
    if (p == null) return;
    final amt = FinanceEngine.asDouble(p['amount']);
    if (amt <= 0) return;
    widget.onSaveTransaction(
      amount: amt,
      type: (p['type'] ?? 'expense').toString(),
      category: (p['category'] ?? _selectedCategory).toString(),
      title: (p['title'] ?? '').toString(),
      walletId: _selectedWalletId,
      note: _smartInputCtrl.text.trim(),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isAr = (widget.state['lang'] ?? 'ar') == 'ar';
    final currency = (widget.state['currency'] ?? 'EGP').toString();
    final wallets = ((widget.state['wallets'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.92,
      ),
      decoration: BoxDecoration(
        color: context.canvasColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Curved Royal-Blue Header Bar
          Container(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [MizanColors.royalNavy, MizanColors.royalPrimary],
              ),
              borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _isAiTab
                      ? (isAr
                          ? 'إدخال ذكي بالصوت والفاتورة ✨'
                          : 'Smart Voice & Receipt AI ✨')
                      : (isAr ? 'إضافة سريعة يدوياً' : 'Quick Manual Entry'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.18),
                    ),
                    child: const Icon(
                      Icons.close_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
          ),

          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                18,
                14,
                18,
                MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Segmented Pill Switcher: Manual vs Smart AI
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: context.surfaceColor,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _isAiTab = false),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: !_isAiTab
                                    ? MizanColors.inkNavy
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                isAr ? 'إدخال يدوي' : 'Manual Pad',
                                style: TextStyle(
                                  color: !_isAiTab
                                      ? Colors.white
                                      : context.textMuted,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _isAiTab = true),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: _isAiTab
                                    ? MizanColors.inkNavy
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                isAr ? '✨ إدخال ذكي AI' : '✨ Smart AI',
                                style: TextStyle(
                                  color: _isAiTab
                                      ? Colors.white
                                      : context.textMuted,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  if (!_isAiTab)
                    _buildManualCalculatorBody(
                      context,
                      isAr: isAr,
                      currency: currency,
                      wallets: wallets,
                    )
                  else
                    _buildSmartAiBody(
                      context,
                      isAr: isAr,
                      currency: currency,
                      wallets: wallets,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildManualCalculatorBody(
    BuildContext context, {
    required bool isAr,
    required String currency,
    required List<Map<String, dynamic>> wallets,
  }) {
    final amt = _evaluatedAmount;
    final hasFormula = _expression.contains(RegExp(r'[+−×÷]'));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Formula & Amount Display Card
        SurfaceCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              // Expense vs Income Toggle Pills
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _typePill(
                    label: isAr ? 'مصروف −' : 'Expense −',
                    active: _txType == 'expense',
                    activeColor: MizanColors.rose,
                    onTap: () => setState(() => _txType = 'expense'),
                  ),
                  const SizedBox(width: 10),
                  _typePill(
                    label: isAr ? 'دخل +' : 'Income +',
                    active: _txType == 'income',
                    activeColor: MizanColors.emerald,
                    onTap: () => setState(() => _txType = 'income'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (hasFormula)
                Text(
                  '$_expression =',
                  style: TextStyle(
                    color: context.textMuted,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              const SizedBox(height: 4),
              Text(
                FinanceEngine.formatCurrency(
                  amt,
                  currency,
                  isAr,
                  showDecimals: _expression.contains('.'),
                ),
                style: TextStyle(
                  color: _txType == 'income'
                      ? MizanColors.emerald
                      : MizanColors.royalPrimary,
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Wallet & Category Horizontal Chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              // Wallet dropdown pill
              if (wallets.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(left: 8, right: 2),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: MizanColors.royalSoftTint,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: wallets.any((w) => w['id'] == _selectedWalletId)
                          ? _selectedWalletId
                          : wallets.first['id'].toString(),
                      dropdownColor: context.surfaceColor,
                      style: const TextStyle(
                        color: MizanColors.royalNavy,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                      items: wallets
                          .map(
                            (w) => DropdownMenuItem<String>(
                              value: w['id'].toString(),
                              child: Text(
                                '💳 ${FinanceEngine.translateWalletName((w['name'] ?? '').toString(), isAr)}',
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setState(() => _selectedWalletId = v);
                        }
                      },
                    ),
                  ),
                ),

              if (_txType == 'expense')
                ...FinanceEngine.expenseCategories
                    .where((c) => c.id != 'income')
                    .map((cat) {
                  final active = _selectedCategory == cat.labelAr;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Text('${cat.emoji} ${cat.label(isAr)}'),
                      selected: active,
                      selectedColor: MizanColors.royalPrimary,
                      backgroundColor: context.surfaceColor,
                      labelStyle: TextStyle(
                        color: active ? Colors.white : context.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                      onSelected: (_) =>
                          setState(() => _selectedCategory = cat.labelAr),
                    ),
                  );
                }),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Optional Note Input
        TextField(
          controller: _noteCtrl,
          decoration: InputDecoration(
            hintText: isAr
                ? 'ملاحظة سريعة (اختياري، مثل: قهوة مع صديق)...'
                : 'Quick note (optional, e.g. Morning coffee)...',
            hintStyle: TextStyle(color: context.textMuted, fontSize: 12.5),
            prefixIcon: Icon(
              Icons.edit_note_rounded,
              color: context.textMuted,
              size: 20,
            ),
            filled: true,
            fillColor: context.surfaceColor,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 4x4 Calculator Grid (`1 2 3 ÷`, `4 5 6 ×`, `7 8 9 −`, `. 0 ⌫ +`)
        for (final row in const [
          ['1', '2', '3', '÷'],
          ['4', '5', '6', '×'],
          ['7', '8', '9', '−'],
          ['.', '0', '⌫', '+'],
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: row.map((k) {
                final isOp = '÷×−+'.contains(k);
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Material(
                      color: isOp
                          ? MizanColors.royalPrimary.withValues(alpha: 0.13)
                          : context.surfaceColor,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => _pressKey(k),
                        child: Container(
                          height: 50,
                          alignment: Alignment.center,
                          child: Text(
                            k,
                            style: TextStyle(
                              color: isOp
                                  ? MizanColors.royalPrimary
                                  : context.textPrimary,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

        const SizedBox(height: 8),
        ElevatedButton(
          onPressed: amt > 0 ? _saveManual : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: MizanColors.royalPrimary,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 15),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          child: Text(
            _txType == 'income'
                ? (isAr
                    ? 'حفظ الدخل فوراً (${FinanceEngine.formatCurrency(amt, currency, true)}) ✓'
                    : 'Save Income Now (${FinanceEngine.formatCurrency(amt, currency, false)}) ✓')
                : (isAr
                    ? 'حفظ المصروف فوراً (${FinanceEngine.formatCurrency(amt, currency, true)}) ✓'
                    : 'Save Expense Now (${FinanceEngine.formatCurrency(amt, currency, false)}) ✓'),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }

  Widget _buildSmartAiBody(
    BuildContext context, {
    required bool isAr,
    required String currency,
    required List<Map<String, dynamic>> wallets,
  }) {
    final voiceEnabled =
        FinanceEngine.isFeatureEnabled(widget.remoteSettings, 'voice_input');
    final ocrEnabled =
        FinanceEngine.isFeatureEnabled(widget.remoteSettings, 'receipt_ocr');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SurfaceCard(
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  if (voiceEnabled)
                    _aiActionButton(
                      icon: _isListening
                          ? Icons.hearing_rounded
                          : Icons.mic_rounded,
                      label: _isListening
                          ? (isAr ? 'جاري الاستماع...' : 'Listening...')
                          : (isAr ? 'تحدث بالصوت' : 'Voice Dictation'),
                      color: _isListening
                          ? MizanColors.rose
                          : MizanColors.royalPrimary,
                      onTap: _toggleVoice,
                    ),
                  if (ocrEnabled)
                    _aiActionButton(
                      icon: Icons.camera_alt_rounded,
                      label: isAr ? 'تصوير فاتورة' : 'Scan Receipt',
                      color: MizanColors.emerald,
                      onTap: () => _pickReceipt(ImageSource.camera),
                    ),
                  if (ocrEnabled)
                    _aiActionButton(
                      icon: Icons.photo_library_rounded,
                      label: isAr ? 'من المعرض' : 'From Gallery',
                      color: MizanColors.violet,
                      onTap: () => _pickReceipt(ImageSource.gallery),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _smartInputCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: isAr
                      ? 'أو اكتب بحرية: "دفعت 145 قهوة وفطار" أو "قبضت 8500 راتب"...'
                      : 'Or type naturally: "Paid 145 for coffee & breakfast"...',
                  hintStyle:
                      TextStyle(color: context.textMuted, fontSize: 12.5),
                  filled: true,
                  fillColor: context.chipColor,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isParsingAi ? null : _analyzeSmartText,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: MizanColors.royalPrimary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                  icon: _isParsingAi
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.auto_awesome_rounded, size: 19),
                  label: Text(
                    isAr
                        ? 'تحليل بالذكاء الاصطناعي ✨'
                        : 'Analyze with Smart AI ✨',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),

        if (_parsedPreview != null) ...[
          const SizedBox(height: 14),
          SurfaceCard(
            border: Border.all(
              color: MizanColors.emerald.withValues(alpha: 0.45),
              width: 1.4,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isAr
                          ? '✨ المعاملة المستخرجة (جاهزة للحفظ)'
                          : '✨ Parsed Transaction Ready',
                      style: const TextStyle(
                        color: MizanColors.emerald,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      FinanceEngine.formatCurrency(
                        FinanceEngine.asDouble(_parsedPreview!['amount']),
                        currency,
                        isAr,
                      ),
                      style: TextStyle(
                        color: context.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '${_parsedPreview!['title']} · ${FinanceEngine.translateCategory((_parsedPreview!['category'] ?? '').toString(), isAr)}',
                  style: TextStyle(
                    color: context.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: _confirmAiParsed,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: MizanColors.emerald,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                  child: Text(
                    isAr ? 'تأكيد وحفظ في المحفظة ✓' : 'Confirm & Save ✓',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _typePill({
    required String label,
    required bool active,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        decoration: BoxDecoration(
          color: active ? activeColor : activeColor.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(99),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : activeColor,
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  Widget _aiActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: 0.14),
              border: Border.all(color: color.withValues(alpha: 0.3)),
            ),
            child: Icon(icon, color: color, size: 26),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
