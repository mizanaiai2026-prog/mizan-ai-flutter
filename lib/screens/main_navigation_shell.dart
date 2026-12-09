import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:quick_actions/quick_actions.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../core/config/app_config.dart';
import '../core/models/finance_engine.dart';
import '../core/services/cloud_sync_service.dart';
import '../core/services/device_services.dart';
import '../core/theme/app_theme.dart';
import '../widgets/finance_tiles.dart';
import 'profile_settings_screen.dart';
import 'quick_add_sheet.dart';
import 'wallets_and_obligations_screens.dart';
import 'wealth_analytics_and_plus_screens.dart';

class MainNavigationShell extends StatefulWidget {
  final Map<String, dynamic> state;
  final Map<String, dynamic>? profile;
  final Map<String, dynamic> remoteSettings;
  final String? localAvatarPath;
  final bool hasPendingSync;
  final ValueChanged<Map<String, dynamic>> onUpdateState;
  final ValueChanged<Map<String, dynamic>> onProfileUpdated;
  final ValueChanged<String?> onUpdateAvatar;
  final VoidCallback onSignedOut;

  const MainNavigationShell({
    super.key,
    required this.state,
    required this.profile,
    required this.remoteSettings,
    required this.localAvatarPath,
    required this.hasPendingSync,
    required this.onUpdateState,
    required this.onProfileUpdated,
    required this.onUpdateAvatar,
    required this.onSignedOut,
  });

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  int _activeTab = 0; // 0: Home, 1: Activity, 2: AI Advisor, 3: Financial Hub

  // Activity filter state
  String _txFilter = 'all'; // 'all' | 'expense' | 'income'
  String _searchQuery = '';

  // AI Advisor state
  final _advisorCtrl = TextEditingController();
  final _advisorScrollCtrl = ScrollController();
  final stt.SpeechToText _advisorSpeech = stt.SpeechToText();
  bool _advisorLoading = false;
  bool _advisorListening = false;

  // Cloud notifications & Shake-to-Blur
  List<Map<String, dynamic>> _cloudNotifications = const [];
  StreamSubscription<AccelerometerEvent>? _accelSub;
  DateTime _lastShakeAt = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _setupQuickActions();
    _setupShakeToBlur();
    _loadNotifications();
  }

  @override
  void dispose() {
    _accelSub?.cancel();
    _advisorCtrl.dispose();
    _advisorScrollCtrl.dispose();
    _advisorSpeech.stop();
    super.dispose();
  }

  void _setupQuickActions() {
    try {
      const qa = QuickActions();
      qa.initialize((shortcutType) {
        if (!mounted) return;
        if (shortcutType == 'quick_manual') {
          _openQuickAdd(mode: 'manual');
        } else if (shortcutType == 'quick_voice') {
          _openQuickAdd(mode: 'voice');
        } else if (shortcutType == 'quick_camera') {
          _openQuickAdd(mode: 'camera');
        }
      });
      final isAr = (widget.state['lang'] ?? 'ar') == 'ar';
      qa.setShortcutItems(<ShortcutItem>[
        ShortcutItem(
          type: 'quick_manual',
          localizedTitle: isAr ? 'إضافة مصروف سريع' : 'Quick Expense',
          icon: 'ic_launcher',
        ),
        ShortcutItem(
          type: 'quick_voice',
          localizedTitle: isAr ? 'تسجيل بالصوت AI' : 'Voice Expense AI',
          icon: 'ic_launcher',
        ),
        ShortcutItem(
          type: 'quick_camera',
          localizedTitle: isAr ? 'تصوير فاتورة AI' : 'Scan Receipt AI',
          icon: 'ic_launcher',
        ),
      ]);
    } catch (_) {}
  }

  void _setupShakeToBlur() {
    try {
      _accelSub = accelerometerEventStream().listen((event) {
        if (widget.state['shakeToBlur'] == false) return;
        final gForce =
            (event.x * event.x + event.y * event.y + event.z * event.z);
        // > ~22.5 m/s^2 squared (~500) indicates an intentional shake
        if (gForce > 520) {
          final now = DateTime.now();
          if (now.difference(_lastShakeAt).inMilliseconds > 1200) {
            _lastShakeAt = now;
            HapticFeedback.mediumImpact();
            _togglePrivacyBlur();
          }
        }
      });
    } catch (_) {}
  }

  Future<void> _loadNotifications() async {
    final rows = await CloudSyncService.instance.fetchCloudNotifications();
    if (mounted) {
      setState(() => _cloudNotifications = rows);
    }
  }

  void _togglePrivacyBlur() {
    final current = widget.state['privacyBlur'] == true;
    final next = <String, dynamic>{
      ...widget.state,
      'privacyBlur': !current,
    };
    widget.onUpdateState(next);
  }

  void _recordTransaction({
    required double amount,
    required String type,
    required String category,
    required String title,
    required String walletId,
    String? note,
  }) {
    final s = FinanceEngine.normalizeState(widget.state);
    final isAr = (s['lang'] ?? 'ar') == 'ar';
    final currency = (s['currency'] ?? 'EGP').toString();

    final txId = 'tx_${DateTime.now().millisecondsSinceEpoch}';
    final newTx = <String, dynamic>{
      'id': txId,
      'title': title,
      'amount': amount,
      'type': type,
      'category': category,
      'walletId': walletId,
      'note': note ?? '',
      'date': DateTime.now().toIso8601String(),
    };

    final txs = (s['transactions'] as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    txs.insert(0, newTx);

    final wallets = (s['wallets'] as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    if (wallets.isNotEmpty) {
      var idx = wallets.indexWhere((w) => w['id'].toString() == walletId);
      if (idx < 0) idx = 0;
      final prevBal = FinanceEngine.asDouble(wallets[idx]['balance']);
      wallets[idx]['balance'] =
          type == 'income' ? prevBal + amount : prevBal - amount;
    }

    final updated = <String, dynamic>{
      ...s,
      'transactions': txs,
      'wallets': wallets,
    };
    widget.onUpdateState(updated);

    // Check 80%/100% Category Budget Cap Alert
    if (type == 'expense') {
      final spec = FinanceEngine.findCategory(category);
      final caps = Map<String, dynamic>.from(updated['budgetCaps'] as Map);
      final cap = FinanceEngine.asDouble(caps[spec.id] ?? caps[spec.labelAr]);
      if (cap > 0) {
        final breakdown = FinanceEngine.categoryBreakdown(updated);
        final match = breakdown.where((e) => e.key.id == spec.id).toList();
        final spent = match.isNotEmpty ? match.first.value : 0.0;
        final pct = ((spent / cap) * 100).round();
        if (pct >= 80) {
          LocalAlertService.triggerBudgetAlert(
            categoryLabel: spec.label(isAr),
            percentage: pct,
            isAr: isAr,
          );
        }
      }
    }

    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isAr
              ? 'تم حفظ "$title" (${FinanceEngine.formatCurrency(amount, currency, true)}) ✓'
              : 'Saved "$title" (${FinanceEngine.formatCurrency(amount, currency, false)}) ✓',
        ),
        action: SnackBarAction(
          label: isAr ? 'تراجع' : 'Undo',
          textColor: MizanColors.emeraldBright,
          onPressed: () => _deleteTransactionWithUndo(txId, showToast: false),
        ),
      ),
    );
  }

  void _deleteTransactionWithUndo(String txId, {bool showToast = true}) {
    final s = FinanceEngine.normalizeState(widget.state);
    final isAr = (s['lang'] ?? 'ar') == 'ar';
    final txs = (s['transactions'] as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final idx = txs.indexWhere((t) => t['id'].toString() == txId);
    if (idx < 0) return;

    final removed = txs.removeAt(idx);
    final amt = FinanceEngine.asDouble(removed['amount']);
    final isIncome = (removed['type'] ?? 'expense').toString() == 'income';
    final wId = (removed['walletId'] ?? '').toString();

    final wallets = (s['wallets'] as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    if (wallets.isNotEmpty) {
      var wIdx = wallets.indexWhere((w) => w['id'].toString() == wId);
      if (wIdx < 0) wIdx = 0;
      final cur = FinanceEngine.asDouble(wallets[wIdx]['balance']);
      wallets[wIdx]['balance'] = isIncome ? cur - amt : cur + amt;
    }

    widget.onUpdateState(<String, dynamic>{
      ...s,
      'transactions': txs,
      'wallets': wallets,
    });

    if (showToast) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr ? 'تم حذف المعاملة' : 'Transaction deleted',
          ),
          action: SnackBarAction(
            label: isAr ? 'استرجاع' : 'Undo',
            textColor: MizanColors.emeraldBright,
            onPressed: () {
              _recordTransaction(
                amount: amt,
                type: isIncome ? 'income' : 'expense',
                category: (removed['category'] ?? 'other').toString(),
                title: (removed['title'] ?? '').toString(),
                walletId: wId,
                note: (removed['note'] ?? '').toString(),
              );
            },
          ),
        ),
      );
    }
  }

  void _openQuickAdd({String mode = 'manual'}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => QuickAddTransactionSheet(
        state: widget.state,
        remoteSettings: widget.remoteSettings,
        initialMode: mode,
        onSaveTransaction: _recordTransaction,
      ),
    );
  }

  void _pushPage(Widget page) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => page),
    );
  }

  void _openPlusPaywall() {
    _pushPage(
      GooglePlayPlusScreen(
        state: widget.state,
        profile: widget.profile,
        remoteSettings: widget.remoteSettings,
        onProfileUpdated: widget.onProfileUpdated,
      ),
    );
  }

  void _openPdfPreview() {
    _pushPage(
      PdfReportPreviewScreen(
        state: widget.state,
        profile: widget.profile,
      ),
    );
  }

  void _openProfileSettings() {
    _pushPage(
      ProfileSettingsScreen(
        state: widget.state,
        profile: widget.profile,
        remoteSettings: widget.remoteSettings,
        localAvatarPath: widget.localAvatarPath,
        onUpdateState: widget.onUpdateState,
        onUpdateAvatar: widget.onUpdateAvatar,
        onOpenPlusPaywall: _openPlusPaywall,
        onOpenPdfPreview: _openPdfPreview,
        onOpenAboutPrivacy: () => _pushPage(
          AboutPrivacyScreen(
            isAr: (widget.state['lang'] ?? 'ar') == 'ar',
            remoteSettings: widget.remoteSettings,
          ),
        ),
        onSignedOut: () {
          Navigator.of(context).popUntil((route) => route.isFirst);
          widget.onSignedOut();
        },
      ),
    );
  }

  void _openCustomizePresetsSheet(bool isAr) {
    final presets = ((widget.state['quickPresets'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final emojiCtrl = TextEditingController(text: '🥪');
    final titleCtrl = TextEditingController();
    final amtCtrl = TextEditingController();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Container(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          decoration: BoxDecoration(
            color: ctx.surfaceColor,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isAr
                    ? 'تخصيص أزرار الإضافة الفورية ⚡'
                    : 'Customize 1-Tap Quick Presets ⚡',
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: List.generate(presets.length, (i) {
                  final p = presets[i];
                  return InputChip(
                    label: Text('${p['emoji']} ${p['title']} · ${p['amount']}'),
                    onDeleted: presets.length > 1
                        ? () {
                            setSheet(() => presets.removeAt(i));
                            widget.onUpdateState(<String, dynamic>{
                              ...widget.state,
                              'quickPresets': presets,
                            });
                          }
                        : null,
                  );
                }),
              ),
              const Divider(height: 24),
              Row(
                children: [
                  SizedBox(
                    width: 56,
                    child: TextField(
                      controller: emojiCtrl,
                      textAlign: TextAlign.center,
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: ctx.chipColor,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: titleCtrl,
                      decoration: InputDecoration(
                        hintText: isAr ? 'الاسم (مثل: غداء)' : 'Label',
                        filled: true,
                        fillColor: ctx.chipColor,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: amtCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        hintText: isAr ? 'السعر' : 'Price',
                        filled: true,
                        fillColor: ctx.chipColor,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: () {
                  final t = titleCtrl.text.trim();
                  final amt = FinanceEngine.asDouble(amtCtrl.text);
                  if (t.isEmpty || amt <= 0) return;
                  presets.add(<String, dynamic>{
                    'id': 'qp_${DateTime.now().millisecondsSinceEpoch}',
                    'emoji': emojiCtrl.text.trim().isNotEmpty
                        ? emojiCtrl.text.trim()
                        : '⚡',
                    'title': t,
                    'amount': amt,
                    'category': FinanceEngine.findCategory(t).labelAr,
                  });
                  widget.onUpdateState(<String, dynamic>{
                    ...widget.state,
                    'quickPresets': presets,
                  });
                  Navigator.of(ctx).pop();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: MizanColors.royalPrimary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                child: Text(
                  isAr ? '+ إضافة الزر السريع' : '+ Add Quick Preset',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openNotificationsSheet(bool isAr) {
    final now = DateTime.now();
    final currentMonthKey = '${now.year}-${now.month}';
    final salary = FinanceEngine.asDouble(widget.state['monthlySalary']);
    final salaryDay = FinanceEngine.asInt(widget.state['salaryDay'], 1);
    final salaryDue = widget.state['autoSalaryEnabled'] != false &&
        salary > 0 &&
        now.day >= salaryDay &&
        (widget.state['lastSalaryCreditedMonth'] ?? '').toString() !=
            currentMonthKey;
    final currency = (widget.state['currency'] ?? 'EGP').toString();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.78,
        ),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        decoration: BoxDecoration(
          color: ctx.surfaceColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isAr ? 'مركز الإشعارات والتنبيهات 🔔' : 'Notification Center 🔔',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (salaryDue)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: MizanColors.emerald.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: MizanColors.emerald.withValues(alpha: 0.4),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      isAr
                          ? '💰 حلّ موعد راتبك الشهري (${FinanceEngine.formatCurrency(salary, currency, true)})'
                          : '💰 Payday Reminder (${FinanceEngine.formatCurrency(salary, currency, false)})',
                      style: const TextStyle(
                        color: MizanColors.emerald,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ElevatedButton(
                      onPressed: () {
                        final wallets = (widget.state['wallets'] as List)
                            .whereType<Map>()
                            .toList();
                        final wId = wallets.isNotEmpty
                            ? wallets.first['id'].toString()
                            : 'w_cash';
                        widget.onUpdateState(<String, dynamic>{
                          ...widget.state,
                          'lastSalaryCreditedMonth': currentMonthKey,
                        });
                        Navigator.of(ctx).pop();
                        _recordTransaction(
                          amount: salary,
                          type: 'income',
                          category: 'دخل وراتب',
                          title: isAr ? 'إيداع الراتب الشهري' : 'Monthly Salary',
                          walletId: wId,
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: MizanColors.emerald,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                      child: Text(
                        isAr
                            ? 'تأكيد إيداع الراتب في المحفظة بضغطة واحدة ✓'
                            : '1-Tap Confirm Salary Deposit ✓',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),
            Flexible(
              child: _cloudNotifications.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 28),
                      child: Text(
                        isAr
                            ? 'لا توجد إشعارات جديدة حالياً — توازنك المالي مستقر ✨'
                            : 'All caught up! Your financial balance looks steady ✨',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: ctx.textMuted, fontSize: 13),
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: _cloudNotifications.length,
                      itemBuilder: (_, i) {
                        final n = _cloudNotifications[i];
                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: ctx.chipColor,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (n['title'] ?? '').toString(),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                (n['body'] ?? n['message'] ?? '').toString(),
                                style: TextStyle(
                                  color: ctx.textMuted,
                                  fontSize: 12.5,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _sendAdvisorMessage(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _advisorLoading) return;
    final isAr = (widget.state['lang'] ?? 'ar') == 'ar';

    final history = ((widget.state['advisorHistory'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    history.add(<String, dynamic>{
      'role': 'user',
      'content': trimmed,
      'time': DateTime.now().toIso8601String(),
    });
    _advisorCtrl.clear();
    widget.onUpdateState(<String, dynamic>{
      ...widget.state,
      'advisorHistory': history,
    });

    setState(() => _advisorLoading = true);
    final reply = await CloudSyncService.instance.askAiAdvisor(
      prompt: trimmed,
      state: widget.state,
      isAr: isAr,
    );
    if (!mounted) return;
    history.add(<String, dynamic>{
      'role': 'assistant',
      'content': reply,
      'time': DateTime.now().toIso8601String(),
    });
    setState(() => _advisorLoading = false);
    widget.onUpdateState(<String, dynamic>{
      ...widget.state,
      'advisorHistory': history,
    });
  }

  Future<void> _toggleAdvisorMic(bool isAr) async {
    if (_advisorListening) {
      await _advisorSpeech.stop();
      setState(() => _advisorListening = false);
      return;
    }
    try {
      final ok = await _advisorSpeech.initialize();
      if (!ok) return;
      setState(() => _advisorListening = true);
      await _advisorSpeech.listen(
        localeId: isAr ? 'ar_EG' : 'en_US',
        onResult: (r) {
          if (!mounted) return;
          setState(() => _advisorCtrl.text = r.recognizedWords);
          if (r.finalResult) {
            setState(() => _advisorListening = false);
          }
        },
      );
    } catch (_) {
      if (mounted) setState(() => _advisorListening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = (widget.state['lang'] ?? 'ar') == 'ar';
    final isPlus = FinanceEngine.isPlusUser(widget.profile);

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        extendBody: true,
        body: IndexedStack(
          index: _activeTab,
          children: [
            _buildHomeTab(context, isAr, isPlus),
            _buildActivityTab(context, isAr),
            _buildAiAdvisorTab(context, isAr, isPlus),
            _buildFinancialHubTab(context, isAr),
          ],
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FreeTierAdBanner(
                isPlus: isPlus,
                remoteSettings: widget.remoteSettings,
              ),
              _buildFloatingCapsuleNavBar(context, isAr),
            ],
          ),
        ),
      ),
    );
  }

  // ==================== TAB 0: HOME (`6:69`) ====================
  Widget _buildHomeTab(BuildContext context, bool isAr, bool isPlus) {
    final s = widget.state;
    final blurred = s['privacyBlur'] == true;
    final currency = (s['currency'] ?? 'EGP').toString();
    final safe = FinanceEngine.safeToSpend(s);
    final totalLiq = FinanceEngine.totalLiquidity(s);
    final monthExp = FinanceEngine.monthlyExpenses(s);
    final score = FinanceEngine.balanceScore(s);
    final streak = FinanceEngine.streakDays(s);
    final breakdown = FinanceEngine.categoryBreakdown(s);
    final txs = ((s['transactions'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final presets = ((s['quickPresets'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final rates = (s['marketRates'] as Map?) ?? const {};
    final wallets = ((s['wallets'] as List?) ?? const [])
        .whereType<Map>()
        .toList();
    final primaryWalletId =
        wallets.isNotEmpty ? wallets.first['id'].toString() : 'w_cash';

    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? (isAr ? 'صباح الخير 👋' : 'Good Morning 👋')
        : (isAr ? 'مساء الخير 👋' : 'Good Evening 👋');
    final displayName = ((s['userName'] ?? widget.profile?['full_name'] ?? '')
            .toString()
            .trim()
            .isNotEmpty)
        ? (s['userName'] ?? widget.profile?['full_name']).toString().trim()
        : (isAr ? 'أهلاً بك في ميزان' : 'Mizan Member');

    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final noSpendActive = (s['noSpendChallengeDate'] ?? '') == todayStr;

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 120),
      child: Stack(
        children: [
          // Atmospheric Royal-Blue Gradient Canvas Header
          Container(
            height: 430,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  MizanColors.royalNavy,
                  MizanColors.royalPrimary,
                  MizanColors.royalBright,
                  context.canvasColor,
                ],
                stops: const [0.0, 0.42, 0.76, 1.0],
              ),
            ),
          ),

          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Top Header: Bell Circle | Centered Greeting Pill | Local Avatar
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      GestureDetector(
                        onTap: () => _openNotificationsSheet(isAr),
                        child: Stack(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color:
                                        Colors.black.withValues(alpha: 0.08),
                                    blurRadius: 10,
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.notifications_none_rounded,
                                color: MizanColors.royalNavy,
                                size: 22,
                              ),
                            ),
                            if (_cloudNotifications.isNotEmpty)
                              Positioned(
                                right: 9,
                                top: 9,
                                child: Container(
                                  width: 9,
                                  height: 9,
                                  decoration: const BoxDecoration(
                                    color: MizanColors.rose,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),

                      // Centered White Greeting Pill
                      Flexible(
                        child: GestureDetector(
                          onTap: _openProfileSettings,
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 10),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(99),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.08),
                                  blurRadius: 12,
                                ),
                              ],
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  greeting,
                                  style: const TextStyle(
                                    color: MizanColors.lightMuted,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: MizanColors.royalNavy,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      // Emerald / Local Photo Avatar -> Profile & Settings
                      GestureDetector(
                        onTap: _openProfileSettings,
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: MizanColors.emerald,
                            border: Border.all(color: Colors.white, width: 2),
                            image: (widget.localAvatarPath != null &&
                                    File(widget.localAvatarPath!).existsSync())
                                ? DecorationImage(
                                    image: FileImage(
                                      File(widget.localAvatarPath!),
                                    ),
                                    fit: BoxFit.cover,
                                  )
                                : null,
                          ),
                          alignment: Alignment.center,
                          child: (widget.localAvatarPath == null ||
                                  !File(widget.localAvatarPath!).existsSync())
                              ? Text(
                                  displayName.characters.first.toUpperCase(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                )
                              : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // 2. Frosted Balance Hero Card with Eye Privacy Blur Button (`6:69`)
                  FrostedGlassBox(
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
                    child: Column(
                      children: [
                        Text(
                          isAr ? 'المتاح للصرف بأمان' : 'Safe to Spend',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.88),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        PrivacyBlur(
                          enabled: blurred,
                          sigma: 10,
                          child: Text(
                            FinanceEngine.formatCurrency(safe, currency, isAr),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 36,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        // 4 Status Pills Row: Plan Badge | Streak | Sync | EYE PRIVACY BUTTON
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            GestureDetector(
                              onTap: _openPlusPaywall,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: isPlus
                                      ? MizanColors.gold.withValues(alpha: 0.28)
                                      : Colors.white.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(
                                    color: isPlus
                                        ? MizanColors.goldSoft
                                        : Colors.white.withValues(alpha: 0.28),
                                  ),
                                ),
                                child: Text(
                                  isPlus ? '👑 PLUS' : '✨ FREE',
                                  style: TextStyle(
                                    color: isPlus
                                        ? MizanColors.goldSoft
                                        : Colors.white,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                            _heroBadge(
                              isAr ? '🔥 $streak يوم' : '🔥 ${streak}d',
                            ),
                            _heroBadge(
                              widget.hasPendingSync
                                  ? (isAr ? '⏳ محلي' : '⏳ Local')
                                  : (isAr ? '☁️ متزامن' : '☁️ Synced'),
                            ),
                            // Eye Button (زرار العين لإخفاء الأرقام بالتمويه الضبابي)
                            GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                _togglePrivacyBlur();
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: blurred
                                      ? Colors.white
                                      : Colors.white.withValues(alpha: 0.20),
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.45),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      blurred
                                          ? Icons.visibility_off_rounded
                                          : Icons.visibility_rounded,
                                      size: 15,
                                      color: blurred
                                          ? MizanColors.royalNavy
                                          : Colors.white,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      blurred
                                          ? (isAr ? 'مخفي' : 'Hidden')
                                          : (isAr ? 'إخفاء' : 'Hide'),
                                      style: TextStyle(
                                        color: blurred
                                            ? MizanColors.royalNavy
                                            : Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 14),
                        Divider(
                          color: Colors.white.withValues(alpha: 0.22),
                          height: 1,
                        ),
                        const SizedBox(height: 12),

                        // 3 Bottom Metrics inside Frosted Card
                        Row(
                          children: [
                            Expanded(
                              child: _heroMetricCol(
                                label: isAr ? 'إجمالي السيولة' : 'Liquidity',
                                value: FinanceEngine.formatCurrency(
                                  totalLiq,
                                  currency,
                                  isAr,
                                ),
                                blurred: blurred,
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 28,
                              color: Colors.white.withValues(alpha: 0.2),
                            ),
                            Expanded(
                              child: _heroMetricCol(
                                label: isAr ? 'مصاريف الشهر' : 'Month Spend',
                                value: FinanceEngine.formatCurrency(
                                  monthExp,
                                  currency,
                                  isAr,
                                ),
                                blurred: blurred,
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 28,
                              color: Colors.white.withValues(alpha: 0.2),
                            ),
                            Expanded(
                              child: _heroMetricCol(
                                label: isAr ? 'مؤشر التوازن' : 'Balance',
                                value: '$score / 100',
                                blurred: false,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 3. Frosted 4-Button Quick Dock (`إضافة`, `التحليلات`, `المحافظ`, `المحاكي`)
                  FrostedGlassBox(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 12,
                    ),
                    borderRadius: 24,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _quickDockItem(
                          icon: Icons.add_rounded,
                          label: isAr ? 'إضافة' : 'Add',
                          onTap: () => _openQuickAdd(mode: 'manual'),
                        ),
                        _quickDockItem(
                          icon: Icons.pie_chart_outline_rounded,
                          label: isAr ? 'التحليلات' : 'Analytics',
                          onTap: () => _pushPage(
                            AnalyticsScreen(
                              state: s,
                              onUpdateState: widget.onUpdateState,
                            ),
                          ),
                        ),
                        _quickDockItem(
                          icon: Icons.account_balance_wallet_outlined,
                          label: isAr ? 'المحافظ' : 'Wallets',
                          onTap: () => _pushPage(
                            WalletsScreen(
                              state: s,
                              onUpdateState: widget.onUpdateState,
                            ),
                          ),
                        ),
                        _quickDockItem(
                          icon: Icons.calculate_outlined,
                          label: isAr ? 'المحاكي' : 'Simulator',
                          onTap: () => _pushPage(
                            PurchaseSimulatorScreen(state: s),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 4. 1-Tap Instant Quick Presets Card (`إضافة فورية بضغطة واحدة ⚡`)
                  SurfaceCard(
                    margin: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              isAr
                                  ? 'إضافة فورية بضغطة واحدة ⚡'
                                  : '1-Tap Instant Log ⚡',
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            GestureDetector(
                              onTap: () => _openCustomizePresetsSheet(isAr),
                              child: Text(
                                isAr ? '+ تخصيص' : '+ Customize',
                                style: const TextStyle(
                                  color: MizanColors.royalPrimary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: presets.map((p) {
                              final amt = FinanceEngine.asDouble(p['amount']);
                              return Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  end: 8,
                                ),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(99),
                                  onTap: () => _recordTransaction(
                                    amount: amt,
                                    type: 'expense',
                                    category: (p['category'] ?? 'أكل ومشروبات')
                                        .toString(),
                                    title: (p['title'] ?? '').toString(),
                                    walletId: primaryWalletId,
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: context.chipColor,
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      '${p['emoji']} ${p['title']} · ${amt.toStringAsFixed(0)}',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 5. Dark-Navy Monthly Wrapped Banner with 3D Stacked Blue Coins
                  if (FinanceEngine.isFeatureEnabled(
                    widget.remoteSettings,
                    'wrapped',
                  ))
                    GestureDetector(
                      onTap: () => _pushPage(MonthlyWrappedScreen(state: s)),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [
                              MizanColors.inkNavy,
                              Color(0xFF102454),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(26),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: MizanColors.royalPrimary
                                          .withValues(alpha: 0.35),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      isAr
                                          ? '• بطاقة الإنجاز الشهري'
                                          : '• Story Summary',
                                      style: const TextStyle(
                                        color: Color(0xFF93C5FD),
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    isAr
                                        ? 'ملخص الشهر جاهز ✨'
                                        : 'Monthly Wrapped Ready ✨',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    isAr
                                        ? 'شاهد مؤشر توازنك وعادات ادخارك في ثوانٍ'
                                        : 'View your balance score & top habits',
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.72),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            const StackedCoinsIllustration(
                              width: 72,
                              height: 64,
                            ),
                          ],
                        ),
                      ),
                    ),

                  // 6. 2-Column Bento: No-Spend Day Challenge | Market Pulse
                  Row(
                    children: [
                      Expanded(
                        child: SurfaceCard(
                          padding: const EdgeInsets.all(16),
                          onTap: () {
                            widget.onUpdateState(<String, dynamic>{
                              ...s,
                              'noSpendChallengeDate':
                                  noSpendActive ? '' : todayStr,
                            });
                          },
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: MizanColors.rose
                                      .withValues(alpha: 0.12),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.local_fire_department_rounded,
                                  color: MizanColors.rose,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                isAr ? 'يوم بدون صرف' : 'No-Spend Day',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: noSpendActive
                                      ? MizanColors.emerald
                                      : context.chipColor,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  noSpendActive
                                      ? (isAr ? 'التحدي نشط ✓' : 'Active ✓')
                                      : (isAr ? 'ابدأ التحدي' : 'Start Today'),
                                  style: TextStyle(
                                    color: noSpendActive
                                        ? Colors.white
                                        : MizanColors.royalPrimary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SurfaceCard(
                          padding: const EdgeInsets.all(16),
                          onTap: () => _pushPage(
                            AssetsPortfolioScreen(
                              state: s,
                              onUpdateState: widget.onUpdateState,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    isAr ? 'نبض السوق' : 'Market Pulse',
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    size: 18,
                                    color: context.textMuted,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              _miniMarketRow(
                                isAr ? 'ذهب 21' : 'Gold 21',
                                FinanceEngine.asDouble(rates['gold21'], 3780)
                                    .toStringAsFixed(0),
                              ),
                              const SizedBox(height: 4),
                              _miniMarketRow(
                                isAr ? 'دولار' : 'USD',
                                FinanceEngine.asDouble(rates['usd'], 49.6)
                                    .toStringAsFixed(2),
                              ),
                              const SizedBox(height: 4),
                              _miniMarketRow(
                                isAr ? 'يورو' : 'EUR',
                                FinanceEngine.asDouble(rates['eur'], 53.4)
                                    .toStringAsFixed(2),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // 7. Top Spending Categories This Month
                  if (breakdown.isNotEmpty)
                    SurfaceCard(
                      margin: const EdgeInsets.only(bottom: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                isAr
                                    ? 'أكثر صرف هذا الشهر'
                                    : 'Top Spending This Month',
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              GestureDetector(
                                onTap: () => _pushPage(
                                  AnalyticsScreen(
                                    state: s,
                                    onUpdateState: widget.onUpdateState,
                                  ),
                                ),
                                child: Text(
                                  isAr ? 'التحليلات ‹' : 'Analytics ›',
                                  style: const TextStyle(
                                    color: MizanColors.royalPrimary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ...breakdown.take(3).map((entry) {
                            final pct = monthExp > 0
                                ? (entry.value / monthExp).clamp(0.05, 1.0)
                                : 0.0;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Column(
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        '${entry.key.emoji} ${entry.key.label(isAr)}',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      PrivacyBlur(
                                        enabled: blurred,
                                        child: Text(
                                          FinanceEngine.formatCurrency(
                                            entry.value,
                                            currency,
                                            isAr,
                                          ),
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 5),
                                  LinearProgressIndicator(
                                    value: pct,
                                    minHeight: 7,
                                    borderRadius: BorderRadius.circular(99),
                                    backgroundColor: context.chipColor,
                                    color: entry.key.color,
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
                    ),

                  // 8. Recent Transactions Card (or Day-1 Empty State Guide)
                  SurfaceCard(
                    margin: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              isAr ? 'آخر المعاملات' : 'Recent Activity',
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            GestureDetector(
                              onTap: () => setState(() => _activeTab = 1),
                              child: Text(
                                isAr ? 'الكل ‹' : 'See All ›',
                                style: const TextStyle(
                                  color: MizanColors.royalPrimary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (txs.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            child: Column(
                              children: [
                                Text(
                                  isAr
                                      ? 'لا توجد معاملات مسجلة بعد — اضغط (+) أو زر قهوة بالأعلى لتسجيل أول حركة في ثانية واحدة!'
                                      : 'No transactions yet — tap (+) or a quick preset above to log your first entry in 1 second!',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: context.textMuted,
                                    fontSize: 12.5,
                                    height: 1.5,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          ...txs.take(4).map(
                                (tx) => TransactionRowTile(
                                  tx: tx,
                                  currency: currency,
                                  isAr: isAr,
                                  privacyBlur: blurred,
                                ),
                              ),
                      ],
                    ),
                  ),

                  // 9. Soft Blue Bottom Smart Tip Card
                  SurfaceCard(
                    color: context.isDark
                        ? MizanColors.inkNavyElevated
                        : MizanColors.royalSoftTint,
                    onTap: _openPdfPreview,
                    child: Row(
                      children: [
                        const GlossyIconBadge(
                          icon: Icons.picture_as_pdf_rounded,
                          size: 42,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isAr
                                    ? 'التقرير المالي الشهري جاهز للطباعة 📄'
                                    : 'Print-Ready A4 PDF Report 📄',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                isAr
                                    ? 'عاين وشارك كشف حسابك المكون من صفحتين بالعربية أو الإنجليزية'
                                    : 'Preview & share your 2-page executive PDF statement',
                                style: TextStyle(
                                  color: context.textMuted,
                                  fontSize: 11.8,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==================== TAB 1: ACTIVITY / TRANSACTIONS ====================
  Widget _buildActivityTab(BuildContext context, bool isAr) {
    final s = widget.state;
    final blurred = s['privacyBlur'] == true;
    final currency = (s['currency'] ?? 'EGP').toString();
    final allTxs = ((s['transactions'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    final filtered = allTxs.where((tx) {
      final type = (tx['type'] ?? 'expense').toString();
      if (_txFilter != 'all' && type != _txFilter) return false;
      if (_searchQuery.trim().isNotEmpty) {
        final q = _searchQuery.trim().toLowerCase();
        final title = (tx['title'] ?? '').toString().toLowerCase();
        final cat = (tx['category'] ?? '').toString().toLowerCase();
        return title.contains(q) || cat.contains(q);
      }
      return true;
    }).toList();

    return Column(
      children: [
        RoyalHeroHeader(
          title: isAr ? 'سجل المعاملات' : 'Transactions Ledger',
          onBack: () => setState(() => _activeTab = 0),
          trailing: GestureDetector(
            onTap: _openPdfPreview,
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.picture_as_pdf_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
          heroCard: Column(
            children: [
              TextField(
                onChanged: (v) => setState(() => _searchQuery = v),
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: isAr
                      ? 'ابحث عن معاملة أو فئة...'
                      : 'Search transactions or category...',
                  hintStyle: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    fontSize: 13,
                  ),
                  prefixIcon:
                      const Icon(Icons.search_rounded, color: Colors.white),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.16),
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(99),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final entry in [
                    MapEntry('all', isAr ? 'الكل' : 'All'),
                    MapEntry('expense', isAr ? 'مصروفات −' : 'Expenses −'),
                    MapEntry('income', isAr ? 'دخل +' : 'Income +'),
                  ])
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: GestureDetector(
                        onTap: () => setState(() => _txFilter = entry.key),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: _txFilter == entry.key
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            entry.value,
                            style: TextStyle(
                              color: _txFilter == entry.key
                                  ? MizanColors.royalNavy
                                  : Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    isAr
                        ? 'لا توجد معاملات مطابقة للبحث.'
                        : 'No matching transactions found.',
                    style: TextStyle(color: context.textMuted),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 120),
                  itemCount: filtered.length,
                  itemBuilder: (ctx, i) {
                    final tx = filtered[i];
                    final id = (tx['id'] ?? '$i').toString();
                    return Dismissible(
                      key: ValueKey<String>(id),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: AlignmentDirectional.centerEnd,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: MizanColors.rose,
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: const Icon(
                          Icons.delete_outline_rounded,
                          color: Colors.white,
                        ),
                      ),
                      onDismissed: (_) => _deleteTransactionWithUndo(id),
                      child: SurfaceCard(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: TransactionRowTile(
                          tx: tx,
                          currency: currency,
                          isAr: isAr,
                          privacyBlur: blurred,
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  // ==================== TAB 2: AI ADVISOR (`8:404` & `39:807`) ====================
  Widget _buildAiAdvisorTab(BuildContext context, bool isAr, bool isPlus) {
    final s = widget.state;
    final currency = (s['currency'] ?? 'EGP').toString();
    final forecast = FinanceEngine.endOfMonthForecast(s);
    final history = ((s['advisorHistory'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    final suggestions = isAr
        ? const [
            'خطة ادخار 15% هذا الشهر',
            'فين التسريب في مصاريفي؟',
            'أقدر أشتري موبايل بالتقسيط؟',
          ]
        : const [
            '15% monthly savings plan',
            'Where are my silent leaks?',
            'Can I afford a new phone?',
          ];

    return Column(
      children: [
        RoyalHeroHeader(
          title: isAr ? 'مستشار ميزان الذكي' : 'Mizan AI Advisor',
          onBack: () => setState(() => _activeTab = 0),
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: MizanColors.gold.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: MizanColors.goldSoft),
            ),
            child: const Text(
              '👑 PLUS AI',
              style: TextStyle(
                color: MizanColors.goldSoft,
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          heroCard: Column(
            children: [
              FrostedGlassBox(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                borderRadius: 99,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: MizanColors.emeraldBright,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        isAr
                            ? 'متصل ببياناتك لحظياً | توقّع آخر الشهر: ${forecast >= 0 ? '+' : '−'}${FinanceEngine.formatCurrency(forecast.abs(), currency, true)}'
                            : 'Live data connected | Forecast: ${forecast >= 0 ? '+' : '−'}${FinanceEngine.formatCurrency(forecast.abs(), currency, false)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (isPlus) ...[
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: suggestions
                        .map(
                          (q) => Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: GestureDetector(
                              onTap: () => _sendAdvisorMessage(q),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  q,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: !isPlus
              ? SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 120),
                  child: SurfaceCard(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      children: [
                        const GlossyIconBadge(
                          icon: Icons.auto_awesome_rounded,
                          size: 56,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          isAr
                              ? 'افتح المستشار المالي الذكي (Mizan Plus)'
                              : 'Unlock Your Personal AI Financial Advisor',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        PrivacyBlur(
                          enabled: true,
                          sigma: 4.5,
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: context.chipColor,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Text(
                              FinanceEngine.detectSilentLeaks(s, isAr).first,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _openPlusPaywall,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: MizanColors.googlePlayGreen,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                            child: Text(
                              isAr
                                  ? 'اشترك في Mizan Plus عبر Google Play'
                                  : 'Upgrade to Mizan Plus via Google Play',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    Expanded(
                      child: ListView(
                        controller: _advisorScrollCtrl,
                        padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
                        children: [
                          if (history.isEmpty)
                            SurfaceCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isAr
                                        ? '✨ تحليل ميزان الذكي الفوري'
                                        : '✨ Mizan AI Live Financial Snapshot',
                                    style: const TextStyle(
                                      color: MizanColors.royalPrimary,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    FinanceEngine.detectSilentLeaks(s, isAr)
                                        .join('\n\n'),
                                    style: const TextStyle(
                                      fontSize: 13.2,
                                      height: 1.6,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ...history.map((msg) {
                            final isUser = msg['role'] == 'user';
                            return Align(
                              alignment: isUser
                                  ? AlignmentDirectional.centerStart
                                  : AlignmentDirectional.centerEnd,
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.all(15),
                                constraints: BoxConstraints(
                                  maxWidth:
                                      MediaQuery.of(context).size.width * 0.84,
                                ),
                                decoration: BoxDecoration(
                                  color: isUser
                                      ? MizanColors.royalPrimary
                                      : context.surfaceColor,
                                  borderRadius: BorderRadius.circular(22),
                                ),
                                child: Text(
                                  (msg['content'] ?? '').toString(),
                                  style: TextStyle(
                                    color: isUser
                                        ? Colors.white
                                        : context.textPrimary,
                                    fontSize: 13.2,
                                    height: 1.6,
                                  ),
                                ),
                              ),
                            );
                          }),
                          if (_advisorLoading)
                            const Padding(
                              padding: EdgeInsets.all(12),
                              child: Center(
                                child: CircularProgressIndicator(),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 108),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: context.surfaceColor,
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: context.borderColor),
                        ),
                        child: Row(
                          children: [
                            IconButton(
                              onPressed: () => _toggleAdvisorMic(isAr),
                              icon: Icon(
                                _advisorListening
                                    ? Icons.hearing_rounded
                                    : Icons.mic_none_rounded,
                                color: _advisorListening
                                    ? MizanColors.rose
                                    : MizanColors.royalPrimary,
                              ),
                            ),
                            Expanded(
                              child: TextField(
                                controller: _advisorCtrl,
                                onSubmitted: _sendAdvisorMessage,
                                decoration: InputDecoration(
                                  hintText: isAr
                                      ? 'اسأل مستشارك المالي...'
                                      : 'Ask your financial advisor...',
                                  border: InputBorder.none,
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: () =>
                                  _sendAdvisorMessage(_advisorCtrl.text),
                              child: Container(
                                width: 40,
                                height: 40,
                                decoration: const BoxDecoration(
                                  color: MizanColors.royalPrimary,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.send_rounded,
                                  color: Colors.white,
                                  size: 18,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  // ==================== TAB 3: FINANCIAL HUB (`9:305`) ====================
  Widget _buildFinancialHubTab(BuildContext context, bool isAr) {
    final s = widget.state;
    final items = <_HubTileSpec>[
      _HubTileSpec(
        icon: Icons.account_balance_wallet_rounded,
        title: isAr ? 'المحافظ والحسابات' : 'Wallets & Cards',
        subtitle: isAr
            ? 'إدارة الكاش والبنوك والتحويل بينها'
            : 'Manage cash, cards & internal transfers',
        onTap: () => _pushPage(
          WalletsScreen(state: s, onUpdateState: widget.onUpdateState),
        ),
      ),
      _HubTileSpec(
        icon: Icons.pie_chart_rounded,
        title: isAr ? 'التحليلات والميزانية' : 'Analytics & Caps',
        subtitle: isAr
            ? 'كاشف التسريبات وسقف الإنفاق الشهري'
            : 'Silent leak detector & category caps',
        onTap: () => _pushPage(
          AnalyticsScreen(state: s, onUpdateState: widget.onUpdateState),
        ),
      ),
      _HubTileSpec(
        icon: Icons.autorenew_rounded,
        title: isAr ? 'الالتزامات والأقساط' : 'Obligations',
        subtitle: isAr
            ? 'الاشتراكات الشهرية وجدول الأقساط'
            : 'Recurring subscriptions & installments',
        onTap: () => _pushPage(
          ObligationsScreen(state: s, onUpdateState: widget.onUpdateState),
        ),
      ),
      _HubTileSpec(
        icon: Icons.savings_rounded,
        title: isAr ? 'الادخار والجمعيات' : 'Goals & Circles',
        subtitle: isAr
            ? 'أهداف الادخار ومواعيد قبض الجمعيات'
            : 'Savings targets & Gam\'eya payouts',
        onTap: () => _pushPage(
          SavingsAndGameyaScreen(
            state: s,
            onUpdateState: widget.onUpdateState,
          ),
        ),
      ),
      _HubTileSpec(
        icon: Icons.receipt_long_rounded,
        title: isAr ? 'الديون وتقسيم الفاتورة' : 'Debts & Bill Split',
        subtitle: isAr
            ? 'فلوس لي وعليّ وتقسيم الفواتير بالـ AI'
            : 'Loans ledger & AI receipt bill splitter',
        onTap: () => _pushPage(
          DebtsAndBillSplitScreen(
            state: s,
            onUpdateState: widget.onUpdateState,
          ),
        ),
      ),
      _HubTileSpec(
        icon: Icons.diamond_rounded,
        title: isAr ? 'الذهب والعملات' : 'Gold & FX Wealth',
        subtitle: isAr
            ? 'متابعة أصولك من الذهب والدولار'
            : 'Track Gold 21K/24K, USD & EUR value',
        onTap: () => _pushPage(
          AssetsPortfolioScreen(
            state: s,
            onUpdateState: widget.onUpdateState,
          ),
        ),
      ),
      _HubTileSpec(
        icon: Icons.psychology_alt_rounded,
        title: isAr ? 'محاكي الشراء الذكي' : 'Purchase Simulator',
        subtitle: isAr
            ? 'اختبر قرار الشراء كاش أو تقسيط'
            : 'Test affordability before buying',
        onTap: () => _pushPage(PurchaseSimulatorScreen(state: s)),
      ),
      _HubTileSpec(
        icon: Icons.mosque_rounded,
        title: isAr ? 'الأدوات وحاسبة الزكاة' : 'Tools & Zakat 2.5%',
        subtitle: isAr
            ? 'حاسبة زكاة المال ومحوّل العملات'
            : 'Automated 2.5% Zakat & FX converter',
        onTap: () => _pushPage(SmartToolsAndZakatScreen(state: s)),
      ),
      _HubTileSpec(
        icon: Icons.picture_as_pdf_rounded,
        title: isAr ? 'التقرير المالي PDF' : 'A4 PDF Statement',
        subtitle: isAr
            ? 'كشف حساب رسمي صفحتان A4 للطباعة'
            : '2-page executive A4 PDF & CSV export',
        onTap: _openPdfPreview,
      ),
      _HubTileSpec(
        icon: Icons.workspace_premium_rounded,
        title: isAr ? 'باقة Mizan Plus' : 'Mizan Plus Plan',
        subtitle: isAr
            ? 'ترقية واستعادة عبر Google Play'
            : 'Automated Google Play subscription',
        onTap: _openPlusPaywall,
      ),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 120),
      child: Column(
        children: [
          // Deep Navy-to-Royal-Blue Illustration Header with 3D Stacked Blue Coins (`9:305`)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  MizanColors.inkNavy,
                  MizanColors.royalNavy,
                  MizanColors.royalPrimary,
                  context.canvasColor,
                ],
                stops: const [0.0, 0.45, 0.78, 1.0],
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  const StackedCoinsIllustration(width: 96, height: 82),
                  const SizedBox(height: 8),
                  Text(
                    isAr
                        ? 'مركز أدوات ميزان المتكامل'
                        : 'Mizan Complete Financial Hub',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isAr
                        ? 'كل ما تحتاجه لإدارة سيولتك ومدخراتك وثروتك في مكان واحد'
                        : 'Everything for your wallets, wealth & obligations in one place',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.82),
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 2-Column Tall Rounded-[28px] Hub Cards matching Figma `9:305`
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 0.94,
              ),
              itemBuilder: (ctx, i) {
                final item = items[i];
                return SurfaceCard(
                  borderRadius: 28,
                  padding: const EdgeInsets.all(16),
                  onTap: item.onTap,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GlossyIconBadge(icon: item.icon, size: 46),
                      const SizedBox(height: 12),
                      Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Expanded(
                        child: Text(
                          item.subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.textMuted,
                            fontSize: 11.5,
                            height: 1.4,
                          ),
                        ),
                      ),
                      Align(
                        alignment: AlignmentDirectional.bottomEnd,
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: const BoxDecoration(
                            color: MizanColors.inkNavy,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            isAr
                                ? Icons.arrow_back_rounded
                                : Icons.arrow_forward_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _openProfileSettings,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                    icon: const Icon(Icons.settings_outlined, size: 18),
                    label: Text(
                      isAr ? 'الإعدادات والتصدير' : 'Settings & Export',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pushPage(
                      AboutPrivacyScreen(
                        isAr: isAr,
                        remoteSettings: widget.remoteSettings,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                    icon: const Icon(Icons.shield_outlined, size: 18),
                    label: Text(
                      isAr
                          ? 'عن ميزان v${AppConfig.appVersion}'
                          : 'About v${AppConfig.appVersion}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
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

  // ==================== FLOATING CAPSULE BOTTOM NAV BAR ====================
  Widget _buildFloatingCapsuleNavBar(BuildContext context, bool isAr) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: context.isDark ? MizanColors.inkNavyElevated : Colors.white,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: context.borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _navItem(
            index: 0,
            icon: Icons.home_rounded,
            label: isAr ? 'الرئيسية' : 'Home',
          ),
          _navItem(
            index: 1,
            icon: Icons.swap_vert_rounded,
            label: isAr ? 'المعاملات' : 'Activity',
          ),
          // 3D Glossy Royal-Blue Center '+' Action Button
          GestureDetector(
            onTap: () => _openQuickAdd(mode: 'manual'),
            onLongPress: () => _openQuickAdd(mode: 'ai'),
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    MizanColors.royalBright,
                    MizanColors.royalPrimary,
                    MizanColors.royalNavy,
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: MizanColors.royalPrimary.withValues(alpha: 0.42),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: const Icon(
                Icons.add_rounded,
                color: Colors.white,
                size: 28,
              ),
            ),
          ),
          _navItem(
            index: 2,
            icon: Icons.auto_awesome_rounded,
            label: isAr ? 'المستشار' : 'Advisor',
          ),
          _navItem(
            index: 3,
            icon: Icons.grid_view_rounded,
            label: isAr ? 'المزيد' : 'Hub',
          ),
        ],
      ),
    );
  }

  Widget _navItem({
    required int index,
    required IconData icon,
    required String label,
  }) {
    final active = _activeTab == index;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _activeTab = index),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 22,
              color: active ? MizanColors.royalPrimary : context.textMuted,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                color: active ? MizanColors.royalPrimary : context.textMuted,
                fontSize: 10.5,
                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heroBadge(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _heroMetricCol({
    required String label,
    required String value,
    required bool blurred,
  }) {
    return Column(
      children: [
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.78),
            fontSize: 10.8,
          ),
        ),
        const SizedBox(height: 3),
        PrivacyBlur(
          enabled: blurred,
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }

  Widget _quickDockItem({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: Colors.white, size: 21),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniMarketRow(String label, String price) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(color: context.textMuted, fontSize: 11.5),
        ),
        Text(
          price,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
        ),
      ],
    );
  }
}

class _HubTileSpec {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _HubTileSpec({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
}
