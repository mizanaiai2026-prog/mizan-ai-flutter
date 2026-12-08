import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:quick_actions/quick_actions.dart';
import 'package:sensors_plus/sensors_plus.dart';
import '../core/models/mizan_state.dart';
import '../core/services/admob_service.dart';
import '../core/services/export_service.dart';
import '../core/services/mizan_backend.dart';
import '../core/services/notification_service.dart';
import '../core/theme/mizan_theme.dart';
import '../widgets/mizan_badges.dart';
import 'add_transaction_sheet.dart';
import 'analytics_screen.dart';
import 'finance_screens.dart';
import 'portfolio_and_split_screens.dart';
import 'settings_screen.dart';
import 'tools_and_plus_screens.dart';

class HomeShell extends StatefulWidget {
  final bool isDark;
  final bool isAr;
  final VoidCallback onToggleTheme;
  final VoidCallback onToggleLang;
  final Map<String, dynamic> globalSettings;
  final List<Map<String, dynamic>> adminNotifications;
  final Map<String, dynamic>? profile;
  final Map<String, dynamic> appData;
  final bool hasPendingSync;
  final String? localAvatarPath;
  final ValueChanged<String> onAvatarChanged;
  final Future<void> Function(Map<String, dynamic>, {Map<String, dynamic>? profilePatch}) onSaveData;
  final VoidCallback onRefreshProfile;
  final VoidCallback onSignedOut;

  const HomeShell({
    super.key,
    required this.isDark,
    required this.isAr,
    required this.onToggleTheme,
    required this.onToggleLang,
    required this.globalSettings,
    required this.adminNotifications,
    required this.profile,
    required this.appData,
    required this.hasPendingSync,
    required this.localAvatarPath,
    required this.onAvatarChanged,
    required this.onSaveData,
    required this.onRefreshProfile,
    required this.onSignedOut,
  });

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tabIndex = 0;
  bool _hideBalances = false;
  bool _salarySnoozed = false;
  String _txFilter = 'all';
  final _searchCtrl = TextEditingController();

  BannerAd? _bannerAd;
  bool _bannerLoaded = false;

  final _chatCtrl = TextEditingController();
  final List<Map<String, String>> _chatMsgs = [];
  bool _chatBusy = false;

  StreamSubscription<UserAccelerometerEvent>? _shakeSub;
  DateTime _lastShake = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _tipTimer;
  int _tipIndex = 0;

  static const _tipsAr = [
    ('مساحة صغيرة، فرق واضح', 'سجّل مصاريفك أول بأول، وخلي ميزان يحسبلك المتاح للصرف بأمان بدون توتر.'),
    ('قاعدة الـ 24 ساعة', 'قبل أي شراء غير ضروري، استنى 24 ساعة — هتكتشف إن نص المشتريات مش محتاجها.'),
    ('ادفع لنفسك أولاً', 'احجز مبلغ الادخار أول ما المرتب ينزل قبل ما تبدأ تصرف باقي الشهر.'),
    ('راقب المصاريف الصغيرة', 'القهوة والدليفري اليومي بيتجمعوا آخر السنة لمبلغ كبير — راقبهم من التحليلات.'),
    ('تحدي يوم بدون صرف', 'جرّب تعمل يومين في الأسبوع بدون أي مصاريف وشوف الفرق في رصيدك.'),
    ('خصوصيتك بلمسة أو هزّة', 'اضغط على زرار العين أو هزّ الموبايل لتضبيب أرقامك المالية فوراً قدام أي حد جنبك.'),
  ];

  static const _tipsEn = [
    ('Small room. Real clarity.', 'Log spending as you go and let Mizan keep your Safe-to-Spend balance crystal clear.'),
    ('The 24-Hour Rule', 'Wait 24 hours before any impulse purchase — half the time you will realize you do not need it.'),
    ('Pay Yourself First', 'Set aside your monthly savings goal the moment your salary arrives.'),
    ('Watch Silent Leaks', 'Daily coffee and delivery add up fast over a year — check Analytics to spot them.'),
    ('No-Spend Day Challenge', 'Aim for two zero-spend days a week and watch your savings grow effortlessly.'),
    ('Instant Privacy Blur', 'Tap the Eye button or shake your phone anytime to blur all financial figures in public.'),
  ];

  bool get _isPlus => MizanState.isPlusUser(widget.profile);
  String get _cur => (widget.appData['settings']?['baseCurrency'] ?? 'EGP').toString();
  bool get _ar => widget.isAr;

  @override
  void initState() {
    super.initState();
    _hideBalances = widget.appData['settings']?['privacyMode'] == true;
    Future.delayed(const Duration(seconds: 3), _setupAds);
    _refreshRates();
    _initQuickActions();
    _initShakeToHide();
    _tipTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      if (mounted) setState(() => _tipIndex = (_tipIndex + 1) % _tipsAr.length);
    });
  }

  void _togglePrivacyBlur() {
    HapticFeedback.lightImpact();
    final nextVal = !_hideBalances;
    setState(() => _hideBalances = nextVal);
    final next = Map<String, dynamic>.from(widget.appData);
    final ns = Map<String, dynamic>.from(next['settings'] ?? {});
    ns['privacyMode'] = nextVal;
    next['settings'] = ns;
    widget.onSaveData(next);
  }

  void _initQuickActions() {
    try {
      const quickActions = QuickActions();
      quickActions.initialize((shortcutType) {
        if (!mounted) return;
        if (shortcutType == 'action_add_expense') _openAddSheet(startInAi: false);
        else if (shortcutType == 'action_ai_scan') _openAddSheet(startInAi: true);
        else if (shortcutType == 'action_advisor') setState(() => _tabIndex = 2);
      });
      quickActions.setShortcutItems(const <ShortcutItem>[
        ShortcutItem(type: 'action_add_expense', localizedTitle: 'إضافة مصروف', icon: 'ic_launcher'),
        ShortcutItem(type: 'action_ai_scan', localizedTitle: 'مسح فاتورة AI', icon: 'ic_launcher'),
        ShortcutItem(type: 'action_advisor', localizedTitle: 'المستشار الذكي', icon: 'ic_launcher'),
      ]);
    } catch (_) {}
  }

  void _initShakeToHide() {
    try {
      _shakeSub = userAccelerometerEventStream().listen((event) {
        if (!mounted) return;
        if (widget.appData['settings']?['shakeToHideEnabled'] == false) return;
        final g = math.sqrt(event.x * event.x + event.y * event.y + event.z * event.z);
        if (g > 15.0 && DateTime.now().difference(_lastShake).inMilliseconds > 1500) {
          _lastShake = DateTime.now();
          _togglePrivacyBlur();
        }
      }, onError: (_) {});
    } catch (_) {}
  }

  void _setupAds() {
    if (!mounted) return;
    final adsGlobal = widget.globalSettings['ads_enabled_global'] != false;
    final bannerOn = widget.globalSettings['ads_banner_enabled'] != false;
    final interOn = widget.globalSettings['ads_interstitial_enabled'] != false;
    final intervalMin = (widget.globalSettings['ads_interstitial_interval_min'] as num?)?.toInt() ?? 5;

    if (!_isPlus && adsGlobal && bannerOn) {
      try {
        _bannerAd = AdMobService.createBanner(
          adUnitId: (widget.globalSettings['admob_banner_id'] ?? '').toString(),
          onLoaded: () {
            if (mounted) setState(() => _bannerLoaded = true);
          },
        );
      } catch (_) {}
    }
    try {
      AdMobService.startTimedInterstitial(
        enabled: adsGlobal && interOn,
        isPlus: _isPlus,
        intervalMinutes: intervalMin,
        adUnitId: (widget.globalSettings['admob_interstitial_id'] ?? '').toString(),
      );
    } catch (_) {}
  }

  bool get _shouldShowBannerHere {
    if (_isPlus || !_bannerLoaded || _bannerAd == null) return false;
    if (widget.globalSettings['ads_enabled_global'] == false ||
        widget.globalSettings['ads_banner_enabled'] == false) return false;
    final placement = (widget.globalSettings['ads_banner_placement'] ?? 'all').toString();
    if (placement == 'all' || placement.isEmpty) return true;
    const tabKeys = ['home', 'transactions', 'copilot', 'hub'];
    return placement == tabKeys[_tabIndex];
  }

  Future<void> _refreshRates() async {
    await MizanBackend.flushOfflineQueue();
    if (!MizanState.isFeatureOn(widget.globalSettings, 'live_rates')) return;
    final live = await MizanBackend.fetchLiveRates();
    if (live != null && mounted) {
      final next = Map<String, dynamic>.from(widget.appData);
      next['prevMarketRates'] = Map<String, dynamic>.from(next['marketRates'] ?? {});
      next['marketRates'] = {...Map<String, dynamic>.from(next['marketRates'] ?? {}), ...live};
      await widget.onSaveData(next);
    }
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    _shakeSub?.cancel();
    _tipTimer?.cancel();
    super.dispose();
  }

  String _fmtRaw(num v, {bool decimals = false}) =>
      '${decimals ? v.toStringAsFixed(2) : v.toStringAsFixed(0)} $_cur';

  void _openPlus() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PlusScreen(
          isAr: _ar,
          globalSettings: widget.globalSettings,
          profile: widget.profile,
          onUpgraded: widget.onRefreshProfile,
        ),
      ),
    );
  }

  void _openSettings() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SettingsScreen(
          isAr: _ar,
          isDark: widget.isDark,
          onToggleTheme: widget.onToggleTheme,
          onToggleLang: widget.onToggleLang,
          data: widget.appData,
          profile: widget.profile,
          isPlus: _isPlus,
          localAvatarPath: widget.localAvatarPath,
          onAvatarChanged: widget.onAvatarChanged,
          onSave: widget.onSaveData,
          onRequirePlus: _openPlus,
          onSignedOut: widget.onSignedOut,
        ),
      ),
    );
  }

  void _openPdfPreview() {
    if (!_isPlus) {
      _openPlus();
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PdfReportPreviewScreen(
          data: widget.appData,
          userName: '${widget.profile?['full_name'] ?? (_ar ? 'مستخدم ميزان' : 'Mizan User')}',
          userCode: '${widget.profile?['user_code'] ?? 'MZ-USER'}',
          initialIsAr: _ar,
        ),
      ),
    );
  }

  void _openNotificationCenter() {
    final s = Map<String, dynamic>.from(widget.appData['settings'] ?? {});
    final now = DateTime.now();
    final ym = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final monthlySal = (num.tryParse('${s['monthlyIncome'] ?? 0}') ?? 0).toDouble();
    final payday = (num.tryParse('${s['salaryPayday'] ?? 0}') ?? 0).toInt();
    final salaryDue = s['autoSalaryEnabled'] == true &&
        monthlySal > 0 &&
        payday > 0 &&
        now.day >= payday &&
        s['lastSalaryConfirmedMonth'] != ym;

    showModalBottomSheet(
      context: context,
      backgroundColor: widget.isDark ? MizanColors.darkSurface : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => Directionality(
        textDirection: _ar ? TextDirection.rtl : TextDirection.ltr,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: MizanColors.muted(context).withOpacity(0.3),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _ar ? 'مركز الإشعارات والتنبيهات' : 'Notification Center',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (salaryDue)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: MizanColors.emerald.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: MizanColors.emerald.withOpacity(0.4)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          _ar
                              ? 'موعد المرتب الشهري (${_fmtRaw(monthlySal)}) حان!'
                              : 'Monthly salary (${_fmtRaw(monthlySal)}) is due!',
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: MizanColors.emerald,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await _addTransaction(
                            type: 'income',
                            amount: monthlySal,
                            category: 'مرتب شهري',
                            notes: _ar ? 'الراتب الشهري' : 'Monthly Salary',
                            walletId: '${s['salaryWalletId'] ?? ''}',
                          );
                          final next = Map<String, dynamic>.from(widget.appData);
                          final ns = Map<String, dynamic>.from(next['settings'] ?? {});
                          ns['lastSalaryConfirmedMonth'] = ym;
                          next['settings'] = ns;
                          await widget.onSaveData(next);
                        },
                        child: Text(_ar ? 'تأكيد الإضافة' : 'Confirm'),
                      ),
                    ],
                  ),
                ),
              if (widget.adminNotifications.isEmpty && !salaryDue)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Column(
                    children: [
                      Icon(Icons.notifications_none_rounded, size: 38, color: MizanColors.muted(context)),
                      const SizedBox(height: 8),
                      Text(
                        _ar ? 'لا توجد إشعارات جديدة حالياً — أمورك متوازنة ✓' : 'All caught up — your finances are in balance ✓',
                        style: TextStyle(fontSize: 12.5, color: MizanColors.muted(context)),
                      ),
                    ],
                  ),
                )
              else
                ...widget.adminNotifications.take(5).map(
                      (n) => Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: MizanColors.royalBlue.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: MizanColors.royalBlue.withOpacity(0.25)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${n['title'] ?? ''}',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                            ),
                            if ('${n['message'] ?? ''}'.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                '${n['message']}',
                                style: TextStyle(fontSize: 11.5, color: MizanColors.muted(context)),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _addTransaction({
    required String type,
    required double amount,
    required String category,
    required String notes,
    String? walletId,
  }) async {
    final next = Map<String, dynamic>.from(widget.appData);
    final wallets = List<Map<String, dynamic>>.from(next['wallets'] ?? []);
    final txs = List<Map<String, dynamic>>.from(next['transactions'] ?? []);
    Map<String, dynamic>? targetWallet;
    for (final w in wallets) {
      if ('${w['id']}' == walletId) {
        targetWallet = w;
        break;
      }
    }
    targetWallet ??= wallets.isNotEmpty ? wallets.first : null;
    if (targetWallet != null) {
      final bal = (num.tryParse('${targetWallet['balance'] ?? 0}') ?? 0).toDouble();
      targetWallet['balance'] = bal + (type == 'income' ? amount : -amount);
    }
    txs.insert(0, {
      'id': 'tx_${DateTime.now().millisecondsSinceEpoch}',
      'type': type,
      'amount': amount,
      'currency': _cur,
      'walletId': targetWallet?['id'] ?? 'w_cash',
      'walletName': targetWallet?['name'] ?? 'كاش',
      'category': category,
      'date': DateTime.now().toIso8601String().substring(0, 10),
      'notes': notes,
    });
    next['wallets'] = wallets;
    next['transactions'] = txs;
    await widget.onSaveData(next);

    if (type == 'expense' && next['settings']?['notifBudgetAlerts'] != false) {
      final budgets = Map<String, dynamic>.from(next['categoryBudgets'] ?? {});
      final cap = (num.tryParse('${budgets[category] ?? 0}') ?? 0).toDouble();
      if (cap > 0) {
        final spentNow = MizanState.monthlyCategoryTotals(next)[category] ?? 0;
        if (spentNow >= cap) {
          NotificationService.showInstant(
            title: _ar
                ? 'تجاوزت سقف ميزانية «$category»!'
                : 'Budget Exceeded: ${MizanState.tCat(category, false)}',
            body: '${spentNow.toStringAsFixed(0)} / ${cap.toStringAsFixed(0)} $_cur',
          );
        } else if (spentNow >= cap * 0.8) {
          NotificationService.showInstant(
            title: _ar
                ? 'تنبيه ميزانية «$category» (80%)'
                : 'Budget Alert (80%): ${MizanState.tCat(category, false)}',
            body: '${spentNow.toStringAsFixed(0)} / ${cap.toStringAsFixed(0)} $_cur',
          );
        }
      }
    }
  }

  Future<void> _toggleNoSpendToday() async {
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final next = Map<String, dynamic>.from(widget.appData);
    final list = List<String>.from(next['noSpendDays'] ?? []);
    if (list.contains(today)) {
      list.remove(today);
    } else {
      list.add(today);
      HapticFeedback.lightImpact();
    }
    next['noSpendDays'] = list;
    await widget.onSaveData(next);
  }

  Future<void> _deleteTransactionWithUndo(Map<String, dynamic> tx) async {
    final backup = Map<String, dynamic>.from(widget.appData);
    final next = Map<String, dynamic>.from(widget.appData);
    final txs = List<Map<String, dynamic>>.from(next['transactions'] ?? [])
      ..removeWhere((t) => t['id'] == tx['id']);
    final wallets = List<Map<String, dynamic>>.from(next['wallets'] ?? []);
    final amt = (num.tryParse('${tx['amount'] ?? 0}') ?? 0).toDouble();
    for (final w in wallets) {
      if ('${w['id']}' == '${tx['walletId']}') {
        final bal = (num.tryParse('${w['balance'] ?? 0}') ?? 0).toDouble();
        w['balance'] = bal + (tx['type'] == 'income' ? -amt : amt);
      }
    }
    next['transactions'] = txs;
    next['wallets'] = wallets;
    await widget.onSaveData(next);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_ar ? 'تم حذف المعاملة' : 'Transaction deleted'),
        action: SnackBarAction(
          label: _ar ? 'تراجع' : 'Undo',
          textColor: MizanColors.emeraldBright,
          onPressed: () => widget.onSaveData(backup),
        ),
      ),
    );
  }

  void _openAddSheet({bool startInAi = false}) {
    final wallets = List<Map<String, dynamic>>.from(widget.appData['wallets'] ?? []);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: widget.isDark ? MizanColors.darkSurface : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => AddTransactionSheet(
        isAr: _ar,
        isPlus: _isPlus,
        currency: _cur,
        wallets: wallets,
        globalSettings: widget.globalSettings,
        startInAiTab: startInAi,
        onRequirePlus: _openPlus,
        onSave: ({
          required type,
          required amount,
          required category,
          required notes,
          required walletId,
        }) =>
            _addTransaction(
          type: type,
          amount: amount,
          category: category,
          notes: notes,
          walletId: walletId,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final surface = isDark ? MizanColors.darkSurface : MizanColors.lightSurface;
    final border = isDark ? MizanColors.darkBorder : MizanColors.lightBorder;
    final muted = isDark ? MizanColors.mutedDark : MizanColors.mutedLight;
    final fullName = (widget.profile?['full_name'] ?? (_ar ? 'عمر' : 'Omar'))
        .toString()
        .split(' ')
        .first;
    final streak = MizanState.calculateStreak(widget.appData);
    final hasAvatar =
        widget.localAvatarPath != null && File(widget.localAvatarPath!).existsSync();

    return Directionality(
      textDirection: _ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        extendBody: true,
        body: Stack(
          children: [
            // Kiwe-Inspired Top Royal-Blue Atmospheric Gradient Backdrop
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: _tabIndex == 0 ? 355 : 175,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 280),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF062385),
                      MizanColors.royalBlue,
                      MizanColors.royalBlueLight.withOpacity(isDark ? 0.45 : 0.82),
                      isDark ? MizanColors.charcoal : MizanColors.lightBg,
                    ],
                    stops: const [0.0, 0.48, 0.80, 1.0],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            ),

            SafeArea(
              bottom: false,
              child: Column(
                children: [
                  // Top Floating Header Bar (Bell + Centered Greeting Pill + Eye Toggle + Avatar)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Notification Bell + Eye Privacy Quick Button
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            GestureDetector(
                              onTap: _openNotificationCenter,
                              child: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.18),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white.withOpacity(0.3)),
                                ),
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    const Icon(Icons.notifications_none_rounded,
                                        color: Colors.white, size: 20),
                                    if (widget.adminNotifications.isNotEmpty)
                                      Positioned(
                                        top: 9,
                                        right: 10,
                                        child: Container(
                                          width: 8,
                                          height: 8,
                                          decoration: const BoxDecoration(
                                            color: MizanColors.emeraldBright,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // Eye Privacy Blur Toggle Button (Always accessible!)
                            GestureDetector(
                              onTap: _togglePrivacyBlur,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: _hideBalances
                                      ? MizanColors.emerald
                                      : Colors.white.withOpacity(0.18),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: _hideBalances
                                        ? Colors.white
                                        : Colors.white.withOpacity(0.3),
                                  ),
                                ),
                                child: Icon(
                                  _hideBalances
                                      ? Icons.visibility_off_rounded
                                      : Icons.visibility_rounded,
                                  color: Colors.white,
                                  size: 19,
                                ),
                              ),
                            ),
                          ],
                        ),

                        // Centered Capsule Greeting Pill (Kiwe Signature)
                        GestureDetector(
                          onTap: _openSettings,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                            decoration: BoxDecoration(
                              color: isDark ? MizanColors.darkSurface : Colors.white,
                              borderRadius: BorderRadius.circular(30),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.1),
                                  blurRadius: 14,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _ar ? 'أهلاً، $fullName 👋' : 'Hi, $fullName 👋',
                                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: _isPlus
                                        ? MizanColors.gold.withOpacity(0.22)
                                        : MizanColors.royalBlue.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    _isPlus ? 'PLUS' : 'FREE',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      color: _isPlus ? const Color(0xFFB47800) : MizanColors.royalBlue,
                                    ),
                                  ),
                                ),
                                if (streak > 0) ...[
                                  const SizedBox(width: 5),
                                  Text(
                                    '🔥$streak',
                                    style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),

                        // User Local Avatar Circle (Taps into Profile & Settings)
                        GestureDetector(
                          onTap: _openSettings,
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white.withOpacity(0.75), width: 1.8),
                            ),
                            child: CircleAvatar(
                              radius: 19,
                              backgroundColor: MizanColors.royalBlueDark,
                              backgroundImage:
                                  hasAvatar ? FileImage(File(widget.localAvatarPath!)) : null,
                              child: hasAvatar
                                  ? null
                                  : Text(
                                      fullName.isNotEmpty
                                          ? fullName.substring(0, 1)
                                          : (_ar ? 'م' : 'U'),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14,
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  Expanded(
                    child: IndexedStack(
                      index: _tabIndex,
                      children: [
                        _buildHomeTab(surface, border, muted),
                        _buildActivityTab(surface, border, muted),
                        _buildAdvisorTab(surface, border, muted),
                        _buildHubTab(surface, border, muted),
                      ],
                    ),
                  ),

                  if (_shouldShowBannerHere)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 78),
                      child: SizedBox(
                        height: _bannerAd!.size.height.toDouble(),
                        width: _bannerAd!.size.width.toDouble(),
                        child: AdWidget(ad: _bannerAd!),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),

        // Floating Capsule Pill Bottom Navigation Bar (Kiwe Redesign 2.0)
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Container(
              height: 68,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF141C27) : Colors.white,
                borderRadius: BorderRadius.circular(36),
                border: Border.all(
                  color: isDark ? MizanColors.darkBorder : Colors.white,
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(isDark ? 0.42 : 0.10),
                    blurRadius: 28,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _navBtn(0, Icons.home_rounded, _ar ? 'الرئيسية' : 'Home'),
                  _navBtn(1, Icons.receipt_long_rounded, _ar ? 'المعاملات' : 'Activity'),
                  GestureDetector(
                    onTap: () => _openAddSheet(),
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF4F86FF), MizanColors.royalBlue, Color(0xFF0A2E9E)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: MizanColors.royalBlue.withOpacity(0.42),
                            blurRadius: 14,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: const Icon(Icons.add_rounded, color: Colors.white, size: 30),
                    ),
                  ),
                  _navBtn(2, Icons.auto_awesome_rounded, _ar ? 'المستشار' : 'Advisor'),
                  _navBtn(3, Icons.grid_view_rounded, _ar ? 'الأدوات' : 'Hub'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _navBtn(int idx, IconData icon, String label) {
    final active = _tabIndex == idx;
    return InkWell(
      onTap: () => setState(() => _tabIndex = idx),
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 22,
              color: active ? MizanColors.royalBlue : MizanColors.muted(context),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                color: active ? MizanColors.royalBlue : MizanColors.muted(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== TAB 0: HOME (KIWE GLASS HERO + PRIVACY BLUR + CARDS) ====================
  Widget _buildHomeTab(Color surface, Color border, Color muted) {
    final s = Map<String, dynamic>.from(widget.appData['settings'] ?? {});
    final now = DateTime.now();
    final todayIso = now.toIso8601String().substring(0, 10);
    final ym = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final monthlySal = (num.tryParse('${s['monthlyIncome'] ?? 0}') ?? 0).toDouble();
    final payday = (num.tryParse('${s['salaryPayday'] ?? 0}') ?? 0).toInt();
    final salaryDue = s['autoSalaryEnabled'] == true &&
        monthlySal > 0 &&
        payday > 0 &&
        now.day >= payday &&
        s['lastSalaryConfirmedMonth'] != ym &&
        !_salarySnoozed;

    final rates = Map<String, dynamic>.from(widget.appData['marketRates'] ?? {});
    final prev = Map<String, dynamic>.from(widget.appData['prevMarketRates'] ?? rates);
    final presets = List<Map<String, dynamic>>.from(widget.appData['quickPresets'] ?? []);
    final allTxs = List<Map<String, dynamic>>.from(widget.appData['transactions'] ?? []);
    final recentTxs = allTxs.take(4).toList();
    final isNoSpendToday = ((widget.appData['noSpendDays'] as List?) ?? []).contains(todayIso);

    final totalLiquidity = MizanState.totalBalance(widget.appData);
    final catMap = MizanState.monthlyCategoryTotals(widget.appData);
    final topCats = catMap.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final totalExp = catMap.values.fold(0.0, (a, b) => a + b);
    final tip = _ar ? _tipsAr[_tipIndex] : _tipsEn[_tipIndex];

    return RefreshIndicator(
      color: MizanColors.royalBlue,
      onRefresh: _refreshRates,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 98),
        children: [
          // Frosted Glass Hero Balance Card over Royal Blue!
          MizanGlassCard(
            tint: widget.isDark
                ? const Color(0xFF0A1D5E).withOpacity(0.55)
                : Colors.white.withOpacity(0.18),
            borderColor: Colors.white.withOpacity(0.32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Text(
                          _ar ? 'المتاح للصرف بأمان' : 'Safe to spend',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white.withOpacity(0.92),
                          ),
                        ),
                        if (widget.hasPendingSync) ...[
                          const SizedBox(width: 6),
                          const Icon(Icons.cloud_off_rounded, size: 14, color: MizanColors.gold),
                        ],
                      ],
                    ),
                    // Dedicated Eye Privacy Button inside Hero Card too!
                    InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: _togglePrivacyBlur,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
                        decoration: BoxDecoration(
                          color: _hideBalances
                              ? MizanColors.emerald.withOpacity(0.88)
                              : Colors.white.withOpacity(0.18),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white.withOpacity(0.3)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _hideBalances
                                  ? Icons.visibility_off_rounded
                                  : Icons.visibility_rounded,
                              size: 14,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              _hideBalances
                                  ? (_ar ? 'مخفي 🔒' : 'Blurred 🔒')
                                  : (_ar ? 'إخفاء' : 'Hide'),
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                PrivacyBlur(
                  hidden: _hideBalances,
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      _fmtRaw(MizanState.safeToSpend(widget.appData), decimals: true),
                      style: const TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                ),
                if (_hideBalances) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.22),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _ar
                          ? 'وضع الخصوصية مفعّل — الأرقام المالية مضببة لحمايتك'
                          : 'Privacy mode active — financial numbers are blurred',
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: MizanColors.emeraldBright,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 3),
                  Text(
                    _ar ? 'بعد خصم الالتزامات والادخار المحجوز' : 'After commitments & reserved savings',
                    style: TextStyle(fontSize: 11, color: Colors.white.withOpacity(0.78)),
                  ),
                ],
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Divider(color: Colors.white24, height: 1),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _kpi(
                      _ar ? 'إجمالي السيولة' : 'Total funds',
                      _fmtRaw(totalLiquidity),
                      Colors.white,
                    ),
                    _kpi(
                      _ar ? 'مصاريف الشهر' : 'Monthly spent',
                      _fmtRaw(MizanState.monthlyExpenses(widget.appData)),
                      Colors.white,
                    ),
                    _kpi(
                      _ar ? 'مؤشر التوازن' : 'Balance score',
                      '${MizanState.balanceScore(widget.appData)} / 100',
                      MizanColors.emeraldBright,
                      blurable: false,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 4 Kiwe-Style Elevated Quick Actions (Add, Analytics, Wallets, PDF Report)
          mizanCard(
            context,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            radius: 26,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _heroQuickBtn(
                  icon: Icons.add_rounded,
                  label: _ar ? 'إضافة' : 'Add',
                  color: MizanColors.royalBlue,
                  onTap: () => _openAddSheet(),
                ),
                _heroQuickBtn(
                  icon: Icons.pie_chart_rounded,
                  label: _ar ? 'التحليلات' : 'Analytics',
                  color: MizanColors.emerald,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AnalyticsScreen(
                        isAr: _ar,
                        data: widget.appData,
                        isPlus: _isPlus,
                        onRequirePlus: _openPlus,
                        onSave: widget.onSaveData,
                      ),
                    ),
                  ),
                ),
                _heroQuickBtn(
                  icon: Icons.account_balance_wallet_rounded,
                  label: _ar ? 'المحافظ' : 'Wallets',
                  color: const Color(0xFF0284C7),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => WalletsScreen(
                        isAr: _ar,
                        data: widget.appData,
                        onSave: widget.onSaveData,
                      ),
                    ),
                  ),
                ),
                _heroQuickBtn(
                  icon: Icons.picture_as_pdf_rounded,
                  label: _ar ? 'تقرير PDF' : 'PDF Report',
                  color: const Color(0xFF7C3AED),
                  onTap: _openPdfPreview,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Admin Announcement / Broadcast Banner if active
          if ((widget.globalSettings['announcement_text'] ?? '').toString().trim().isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: MizanColors.royalBlue.withOpacity(0.1),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: MizanColors.royalBlue.withOpacity(0.35)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.campaign_rounded, size: 20, color: MizanColors.royalBlue),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${widget.globalSettings['announcement_text']}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),

          if (salaryDue)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: MizanColors.emerald.withOpacity(0.12),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: MizanColors.emerald.withOpacity(0.45)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _ar ? 'تأكيد نزول المرتب الشهري 💰' : 'Confirm Monthly Salary 💰',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: MizanColors.emerald,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _ar
                        ? 'هل نزل مرتبك (${_fmtRaw(monthlySal)}) هذا الشهر؟'
                        : 'Did your salary (${_fmtRaw(monthlySal)}) arrive?',
                    style: const TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: MizanColors.emerald,
                            foregroundColor: Colors.white,
                            elevation: 0,
                          ),
                          onPressed: () async {
                            await _addTransaction(
                              type: 'income',
                              amount: monthlySal,
                              category: 'مرتب شهري',
                              notes: _ar ? 'الراتب الشهري' : 'Monthly Salary',
                              walletId: '${s['salaryWalletId'] ?? ''}',
                            );
                            final next = Map<String, dynamic>.from(widget.appData);
                            final ns = Map<String, dynamic>.from(next['settings'] ?? {});
                            ns['lastSalaryConfirmedMonth'] = ym;
                            next['settings'] = ns;
                            await widget.onSaveData(next);
                          },
                          child: Text(
                            _ar ? 'نعم، أضفه الآن' : 'Yes, add it',
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => setState(() => _salarySnoozed = true),
                          child: Text(
                            _ar ? 'لاحقاً' : 'Not yet',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

          // Zero / Empty State Onboarding Guide (Screen 35)
          if (allTxs.isEmpty && totalLiquidity <= 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: mizanCard(
                context,
                borderColor: MizanColors.royalBlue.withOpacity(0.35),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const MizanGlossyIconTile(
                          icon: Icons.rocket_launch_rounded,
                          color: MizanColors.royalBlue,
                          size: 40,
                          iconSize: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _ar ? 'ابدأ ميزانك في خطوتين!' : 'Kickstart Your Balance in 2 Steps!',
                            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _ar
                          ? 'أضف رصيدك الحالي في المحافظ أو سجّل أول معاملة لكي يحسب لك ميزان «المتاح للصرف بأمان» تلقائياً.'
                          : 'Add your opening wallet balance or log your first transaction to calculate your Safe-to-Spend balance.',
                      style: TextStyle(fontSize: 12, color: muted, height: 1.5),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: MizanColors.royalBlue,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => WalletsScreen(
                                  isAr: _ar,
                                  data: widget.appData,
                                  onSave: widget.onSaveData,
                                ),
                              ),
                            ),
                            child: Text(
                              _ar ? 'ضبط رصيد المحفظة' : 'Set Wallet Balance',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                            onPressed: () => _openAddSheet(),
                            child: Text(
                              _ar ? '+ أول معاملة' : '+ First Entry',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

          // 1-Tap Quick Spend & No-Spend Day Challenge Strip
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                ActionChip(
                  avatar: Icon(
                    isNoSpendToday ? Icons.check_circle_rounded : Icons.eco_rounded,
                    size: 16,
                    color: MizanColors.emerald,
                  ),
                  label: Text(
                    isNoSpendToday
                        ? (_ar ? 'يوم بدون صرف ✓' : 'No-Spend Day ✓')
                        : (_ar ? 'تحدي: يوم بدون صرف' : 'No-Spend Day'),
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: MizanColors.emerald,
                    ),
                  ),
                  backgroundColor: MizanColors.emerald.withOpacity(0.12),
                  side: BorderSide(color: MizanColors.emerald.withOpacity(0.38)),
                  onPressed: _toggleNoSpendToday,
                ),
                const SizedBox(width: 8),
                ...presets.map(
                  (p) => Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ActionChip(
                      label: Text(
                        '⚡ ${MizanState.tCat('${p['label']}', _ar)} · ${p['amount']} $_cur',
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                      ),
                      backgroundColor: surface,
                      side: BorderSide(color: border),
                      onPressed: () async {
                        await _addTransaction(
                          type: 'expense',
                          amount: (num.tryParse('${p['amount']}') ?? 0).toDouble(),
                          category: '${p['category']}',
                          notes: MizanState.tCat('${p['label']}', _ar),
                        );
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                _ar
                                    ? 'تم تسجيل ${p['label']} بضغطة واحدة ✓'
                                    : 'Logged ${MizanState.tCat('${p['label']}', false)} ✓',
                              ),
                            ),
                          );
                        }
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Kiwe-Style Dark Royal-Blue Monthly Wrapped Banner
          GestureDetector(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => WrappedScreen(isAr: _ar, data: widget.appData)),
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0B132B), Color(0xFF0E2F9C), MizanColors.royalBlue],
                  begin: Alignment.centerRight,
                  end: Alignment.centerLeft,
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: MizanColors.royalBlue.withOpacity(0.22),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const MizanGlossyIconTile(
                    icon: Icons.insights_rounded,
                    color: MizanColors.emerald,
                    size: 44,
                    iconSize: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _ar ? 'ملخص الشهر وتوازنك المالي' : 'Monthly Wrapped & Balance Score',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _ar
                              ? 'شوف تطور مصاريفك وأيام التزامك هذا الشهر'
                              : 'Review your monthly score, streaks, and savings',
                          style: const TextStyle(fontSize: 11, color: Color(0xFFDBEAFE)),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.18),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _ar ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded,
                      color: Colors.white,
                      size: 17,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Monthly Spending Insights Card
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _ar ? 'أعلى فئات المصاريف هذا الشهر' : 'Top Monthly Categories',
                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AnalyticsScreen(
                            isAr: _ar,
                            data: widget.appData,
                            isPlus: _isPlus,
                            onRequirePlus: _openPlus,
                            onSave: widget.onSaveData,
                          ),
                        ),
                      ),
                      child: Text(
                        _ar ? 'التفاصيل ←' : 'Details →',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: MizanColors.royalBlue,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (topCats.isEmpty)
                  Text(
                    _ar
                        ? 'سجّل أول مصروف لعرض التوزيع البياني الفوري هنا.'
                        : 'Log your first expense to see live category charts here.',
                    style: TextStyle(fontSize: 12, color: muted),
                  )
                else
                  ...topCats.take(3).map((e) {
                    final pct = totalExp > 0 ? (e.value / totalExp).clamp(0.0, 1.0) : 0.0;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 11),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                MizanState.tCat(e.key, _ar),
                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                              ),
                              PrivacyBlur(
                                hidden: _hideBalances,
                                child: Text(
                                  '${e.value.toStringAsFixed(0)} $_cur (${(pct * 100).round()}%)',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: MizanColors.royalBlue,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          LinearProgressIndicator(
                            value: pct,
                            minHeight: 7.5,
                            backgroundColor: border,
                            color: MizanColors.royalBlue,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Recent Transactions Section
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _ar ? 'آخر المعاملات' : 'Recent Transactions',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              GestureDetector(
                onTap: () => setState(() => _tabIndex = 1),
                child: Text(
                  _ar ? 'عرض الكل ←' : 'View all →',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: MizanColors.royalBlue,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (recentTxs.isEmpty)
            mizanCard(
              context,
              child: Text(
                _ar
                    ? 'لا توجد معاملات مسجلة بعد — اضغط على الزر الأزرق (+) بالأسفل للإضافة.'
                    : 'No transactions yet — tap the blue (+) button below to log your first entry.',
                style: TextStyle(fontSize: 12, color: muted),
              ),
            )
          else
            mizanCard(
              context,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Column(
                children: List.generate(recentTxs.length, (i) {
                  final t = recentTxs[i];
                  final isInc = t['type'] == 'income';
                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            CategoryIconBadge(category: '${t['category'] ?? ''}', isIncome: isInc),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${t['notes'] ?? MizanState.tCat('${t['category']}', _ar)}',
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                                  ),
                                  Text(
                                    '${t['date']} · ${MizanState.tWallet('${t['walletName'] ?? 'كاش'}', _ar)}',
                                    style: TextStyle(fontSize: 11, color: muted),
                                  ),
                                ],
                              ),
                            ),
                            PrivacyBlur(
                              hidden: _hideBalances,
                              child: Directionality(
                                textDirection: TextDirection.ltr,
                                child: Text(
                                  '${isInc ? '+' : '−'} ${(num.tryParse('${t['amount'] ?? 0}') ?? 0).toStringAsFixed(0)} $_cur',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: isInc ? MizanColors.emerald : null,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (i < recentTxs.length - 1) Divider(color: border.withOpacity(0.6), height: 1),
                    ],
                  );
                }),
              ),
            ),

          // Live Market Pulse (Gold & FX)
          if (MizanState.isFeatureOn(widget.globalSettings, 'live_rates')) ...[
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _ar ? 'نبض السوق (ذهب وعملات)' : 'Live Market Pulse',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
                GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AssetsPortfolioScreen(
                        isAr: _ar,
                        data: widget.appData,
                        isPlus: _isPlus,
                        onRequirePlus: _openPlus,
                        onSave: widget.onSaveData,
                      ),
                    ),
                  ),
                  child: Text(
                    _ar ? 'محفظة أصولي ←' : 'My portfolio →',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: MizanColors.royalBlue,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.55,
              children: [
                _marketTile(
                  _ar ? 'ذهب عيار 21 / جم' : 'Gold 21K / g',
                  (rates['gold21Egp'] ?? 4650).toDouble(),
                  (prev['gold21Egp'] ?? 4650).toDouble(),
                  Icons.layers_rounded,
                  const Color(0xFFD97706),
                  surface: surface,
                  border: border,
                ),
                _marketTile(
                  _ar ? 'ذهب عيار 24 / جم' : 'Gold 24K / g',
                  (rates['gold24Egp'] ?? 5314).toDouble(),
                  (prev['gold24Egp'] ?? 5314).toDouble(),
                  Icons.layers_rounded,
                  const Color(0xFFD97706),
                  surface: surface,
                  border: border,
                ),
                _marketTile(
                  _ar ? 'الدولار الأمريكي' : 'US Dollar',
                  (rates['usdEgp'] ?? 50.8).toDouble(),
                  (prev['usdEgp'] ?? 50.8).toDouble(),
                  Icons.attach_money_rounded,
                  MizanColors.emerald,
                  surface: surface,
                  border: border,
                ),
                _marketTile(
                  _ar ? 'اليورو الأوروبي' : 'Euro',
                  (rates['eurEgp'] ?? 53.6).toDouble(),
                  (prev['eurEgp'] ?? 53.6).toDouble(),
                  Icons.euro_rounded,
                  MizanColors.royalBlue,
                  surface: surface,
                  border: border,
                ),
              ],
            ),
          ],

          // Auto-Rotating Financial Tip Card
          const SizedBox(height: 16),
          mizanCard(
            context,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 500),
              child: Column(
                key: ValueKey('tip_$_tipIndex'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.auto_awesome_rounded, size: 16, color: MizanColors.royalBlue),
                      const SizedBox(width: 6),
                      Text(
                        _ar ? 'نصيحة ميزان الذكية' : 'Mizan Smart Tip',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: MizanColors.royalBlue,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(tip.$1, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(tip.$2, style: TextStyle(fontSize: 12, height: 1.5, color: muted)),
                ],
              ),
            ),
          ),

          if (!_isPlus) ...[
            const SizedBox(height: 14),
            GestureDetector(
              onTap: _openPlus,
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF07268A), MizanColors.royalBlue],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'MIZAN PLUS · GOOGLE PLAY',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: MizanColors.gold,
                              letterSpacing: 0.8,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _ar ? 'افتح المستشار الذكي وتقارير PDF بدون إعلانات' : 'Unlock AI Advisor & A4 PDF Reports Ad-Free',
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        _ar ? 'ترقية الآن' : 'Upgrade',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: MizanColors.royalBlueDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _heroQuickBtn({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MizanGlossyIconTile(icon: icon, color: color, size: 44, iconSize: 22),
            const SizedBox(height: 7),
            Text(
              label,
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kpi(String t, String v, Color valColor, {bool blurable = true}) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t, style: TextStyle(fontSize: 10.5, color: Colors.white.withOpacity(0.75))),
          const SizedBox(height: 3),
          PrivacyBlur(
            hidden: blurable && _hideBalances,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                v,
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: valColor),
              ),
            ),
          ),
        ],
      );

  Widget _marketTile(
    String title,
    double val,
    double prev,
    IconData icon,
    Color accent, {
    required Color surface,
    required Color border,
  }) {
    final diff = val - prev;
    return mizanCard(
      context,
      padding: const EdgeInsets.all(14),
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: MizanColors.muted(context),
                  ),
                ),
              ),
              Icon(icon, size: 17, color: accent),
            ],
          ),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              '${val.toStringAsFixed(val > 100 ? 0 : 2)} EGP',
              style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
            ),
          ),
          Text(
            diff > 0.01
                ? (_ar ? '▲ مرتفع' : '▲ Up')
                : diff < -0.01
                    ? (_ar ? '▼ منخفض' : '▼ Down')
                    : (_ar ? '● تحديث مباشر' : '● Live rate'),
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: diff > 0.01
                  ? MizanColors.emerald
                  : diff < -0.01
                      ? MizanColors.danger
                      : MizanColors.royalBlue,
            ),
          ),
        ],
      ),
    );
  }

  // ==================== TAB 1: ACTIVITY ====================
  Widget _buildActivityTab(Color surface, Color border, Color muted) {
    final allTxs = List<Map<String, dynamic>>.from(widget.appData['transactions'] ?? []);
    final q = _searchCtrl.text.trim().toLowerCase();
    final txs = allTxs.where((t) {
      if (_txFilter != 'all' && t['type'] != _txFilter) return false;
      if (q.isNotEmpty && !'${t['notes']} ${t['category']}'.toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 98),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              _ar ? 'سجل المعاملات' : 'Activity Ledger',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(
                backgroundColor: Colors.white.withOpacity(0.18),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: _openPdfPreview,
              icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
              label: Text(
                _ar ? 'كشف PDF' : 'PDF Statement',
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: _ar ? 'ابحث في معاملاتك...' : 'Search transactions...',
            prefixIcon: const Icon(Icons.search_rounded, size: 20),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _filterChip('all', _ar ? 'الكل (${allTxs.length})' : 'All (${allTxs.length})'),
            const SizedBox(width: 8),
            _filterChip('expense', _ar ? 'مصروفات' : 'Expenses'),
            const SizedBox(width: 8),
            _filterChip('income', _ar ? 'دخل' : 'Income'),
          ],
        ),
        const SizedBox(height: 14),
        if (txs.isEmpty)
          mizanCard(
            context,
            padding: const EdgeInsets.all(30),
            child: Column(
              children: [
                Icon(Icons.receipt_long_outlined, size: 36, color: muted),
                const SizedBox(height: 10),
                Text(
                  _ar ? 'لا توجد معاملات مطابقة حالياً.' : 'No matching transactions found.',
                  style: TextStyle(fontSize: 13, color: muted),
                ),
              ],
            ),
          ),
        ...txs.map((t) {
          final isInc = t['type'] == 'income';
          return Dismissible(
            key: Key('${t['id']}'),
            direction: DismissDirection.endToStart,
            background: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              alignment: Alignment.centerLeft,
              decoration: BoxDecoration(
                color: MizanColors.danger,
                borderRadius: BorderRadius.circular(22),
              ),
              child: const Icon(Icons.delete_outline, color: Colors.white),
            ),
            onDismissed: (_) => _deleteTransactionWithUndo(t),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: mizanCard(
                context,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                radius: 22,
                child: Row(
                  children: [
                    CategoryIconBadge(category: '${t['category'] ?? ''}', isIncome: isInc),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${t['notes'] ?? MizanState.tCat('${t['category']}', _ar)}',
                            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                          ),
                          Text(
                            '${t['date']} · ${MizanState.tWallet('${t['walletName'] ?? 'كاش'}', _ar)}',
                            style: TextStyle(fontSize: 11, color: muted),
                          ),
                        ],
                      ),
                    ),
                    PrivacyBlur(
                      hidden: _hideBalances,
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          '${isInc ? '+' : '−'} ${(num.tryParse('${t['amount'] ?? 0}') ?? 0).toStringAsFixed(2)} $_cur',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: isInc ? MizanColors.emerald : null,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _filterChip(String key, String label) {
    final active = _txFilter == key;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: active ? Colors.white : null,
        ),
      ),
      selected: active,
      selectedColor: MizanColors.royalBlue,
      onSelected: (_) => setState(() => _txFilter = key),
    );
  }

  // ==================== TAB 2: AI ADVISOR (WITH PERSONALIZED BLURRED TEASER FOR FREE) ====================
  Widget _buildAdvisorTab(Color surface, Color border, Color muted) {
    if (!MizanState.isFeatureOn(widget.globalSettings, 'ai_advisor')) {
      return Center(
        child: Text(
          _ar ? 'المستشار الذكي متوقف مؤقتاً من الإدارة.' : 'AI Advisor is temporarily paused.',
          style: TextStyle(color: muted),
        ),
      );
    }

    final forecast = MizanState.endOfMonthForecast(widget.appData);

    if (!_isPlus) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 98),
        children: [
          Text(
            _ar ? 'المستشار المالي الذكي AI' : 'AI Financial Advisor',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white),
          ),
          const SizedBox(height: 16),
          mizanCard(
            context,
            borderColor: MizanColors.royalBlue.withOpacity(0.35),
            child: Column(
              children: [
                const MizanGlossyIconTile(
                  icon: Icons.auto_awesome_rounded,
                  color: MizanColors.royalBlue,
                  size: 58,
                  iconSize: 28,
                ),
                const SizedBox(height: 14),
                Text(
                  _ar ? 'تحليل ذكي مخصص لأرقامك الحقيقية' : 'Personalized AI Forecast for Your Money',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  _ar
                      ? 'المستشار الذكي يحلل مصاريفك ويتوقع رصيدك آخر الشهر ويجاوبك على أي سؤال مالي فوراً.'
                      : 'Get instant answers about your daily budget, spending leaks, and end-of-month forecast.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, height: 1.55, color: muted),
                ),
                const SizedBox(height: 16),
                // Blurred Personalized Teaser Box (Screen 30)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: MizanColors.royalBlue.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    children: [
                      Text(
                        _ar ? 'معاينة توقع رصيدك نهاية الشهر:' : 'Your Projected End-of-Month Balance:',
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      PrivacyBlur(
                        hidden: true,
                        sigma: 6.5,
                        child: Text(
                          '${forecast.toStringAsFixed(0)} $_cur',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: MizanColors.royalBlue,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: MizanColors.playGreen,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: _openPlus,
                    icon: const Icon(Icons.shop_two_rounded, size: 20),
                    label: Text(
                      _ar ? 'افتح المستشار عبر Google Play' : 'Unlock via Google Play',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final quickQs = _ar
        ? ['أقدر أصرف كام النهارده بأمان؟', 'إيه أكتر حاجة بصرف عليها؟', 'إزاي أوفر 20% من دخلي؟']
        : ['How much can I safely spend today?', 'Where does most of my money go?', 'How can I save 20% this month?'];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _ar ? 'مستشارك المالي الذكي' : 'Mizan AI Advisor',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white),
          ),
          const SizedBox(height: 10),
          mizanCard(
            context,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            radius: 18,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _ar ? 'توقّع رصيد آخر الشهر:' : 'End-of-Month Forecast:',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                PrivacyBlur(
                  hidden: _hideBalances,
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      '${forecast.toStringAsFixed(0)} $_cur',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: forecast >= 0 ? MizanColors.emerald : MizanColors.danger,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (_chatMsgs.isEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: quickQs
                  .map(
                    (q) => ActionChip(
                      label: Text(q, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                      backgroundColor: surface,
                      side: BorderSide(color: border),
                      onPressed: () {
                        _chatCtrl.text = q;
                        _sendChat();
                      },
                    ),
                  )
                  .toList(),
            ),
          const SizedBox(height: 10),
          Expanded(
            child: ListView.builder(
              itemCount: _chatMsgs.length,
              itemBuilder: (_, i) {
                final m = _chatMsgs[i];
                final isUser = m['role'] == 'user';
                return Align(
                  alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isUser ? MizanColors.royalBlue : surface,
                      borderRadius: BorderRadius.circular(20),
                      border: isUser ? null : Border.all(color: border),
                    ),
                    child: Text(
                      m['text'] ?? '',
                      style: TextStyle(
                        fontSize: 12.8,
                        height: 1.55,
                        color: isUser ? Colors.white : null,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _chatCtrl,
                  decoration: InputDecoration(
                    hintText: _ar ? 'اسأل مستشارك المالي...' : 'Ask your AI advisor...',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 50,
                width: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    padding: EdgeInsets.zero,
                    backgroundColor: MizanColors.royalBlue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: _chatBusy ? null : _sendChat,
                  child: _chatBusy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.send_rounded, size: 20),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _sendChat() async {
    final q = _chatCtrl.text.trim();
    if (q.isEmpty) return;
    _chatCtrl.clear();
    setState(() {
      _chatMsgs.add({'role': 'user', 'text': q});
      _chatBusy = true;
    });
    final reply = await MizanBackend.askAiAdvisor(
      prompt: q,
      lang: _ar ? 'ar' : 'en',
      contextData: {
        'balance': MizanState.totalBalance(widget.appData),
        'expenses': MizanState.monthlyExpenses(widget.appData),
        'safeToSpend': MizanState.safeToSpend(widget.appData),
      },
    );
    if (mounted) {
      setState(() {
        _chatMsgs.add({'role': 'ai', 'text': reply});
        _chatBusy = false;
      });
    }
  }

  // ==================== TAB 3: KIWE 2-COLUMN GLOSSY FINANCIAL HUB ====================
  Widget _buildHubTab(Color surface, Color border, Color muted) {
    final country = (widget.profile?['country'] ?? 'مصر').toString();
    final gs = widget.globalSettings;
    final cards = <(String, String, IconData, Color, VoidCallback)>[
      (
        _ar ? 'تقرير PDF المالي' : 'A4 PDF Report',
        _ar ? 'معاينة وطباعة كشف صفحتين' : '2-page executive PDF',
        Icons.picture_as_pdf_rounded,
        MizanColors.royalBlue,
        _openPdfPreview,
      ),
      if (MizanState.isFeatureOn(gs, 'travel_budgets'))
        (
          _ar ? 'التحليلات والميزانية' : 'Analytics & Caps',
          _ar ? 'رسوم بيانية وتقويم حراري' : 'Charts, heatmap & limits',
          Icons.pie_chart_rounded,
          MizanColors.emerald,
          () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AnalyticsScreen(
                    isAr: _ar,
                    data: widget.appData,
                    isPlus: _isPlus,
                    onRequirePlus: _openPlus,
                    onSave: widget.onSaveData,
                  ),
                ),
              ),
        ),
      if (MizanState.isFeatureOn(gs, 'wallets'))
        (
          _ar ? 'المحافظ والتحويل' : 'Wallets',
          _ar ? 'البنوك والتحويل الداخلي' : 'Banks & transfers',
          Icons.account_balance_wallet_rounded,
          const Color(0xFF0284C7),
          () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => WalletsScreen(
                    isAr: _ar,
                    data: widget.appData,
                    onSave: widget.onSaveData,
                  ),
                ),
              ),
        ),
      (
        _ar ? 'محفظة الذهب والعملات' : 'Gold & FX Assets',
        _ar ? 'قيمة أصولك وربحك لحظياً' : 'Live gold & FX value',
        Icons.layers_rounded,
        const Color(0xFFD97706),
        () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => AssetsPortfolioScreen(
                  isAr: _ar,
                  data: widget.appData,
                  isPlus: _isPlus,
                  onRequirePlus: _openPlus,
                  onSave: widget.onSaveData,
                ),
              ),
            ),
      ),
      if (MizanState.isFeatureOn(gs, 'obligations'))
        (
          _ar ? 'الأقساط والاشتراكات' : 'Obligations',
          _ar ? 'تعديل الأسعار وإضافة مخصص' : 'Editable & custom subs',
          Icons.subscriptions_rounded,
          const Color(0xFF7C3AED),
          () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ObligationsScreen(
                    isAr: _ar,
                    data: widget.appData,
                    globalSettings: widget.globalSettings,
                    country: country,
                    isPlus: _isPlus,
                    onRequirePlus: _openPlus,
                    onSave: widget.onSaveData,
                  ),
                ),
              ),
        ),
      if (MizanState.isFeatureOn(gs, 'tools_gameya') || MizanState.isFeatureOn(gs, 'savings_zakat'))
        (
          _ar ? 'الأهداف والجمعيات' : 'Goals & Gam\'eya',
          _ar ? 'ادخار وموعد قبض دورك' : 'Savings & payouts',
          Icons.groups_rounded,
          MizanColors.royalBlue,
          () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => SavingsScreen(
                    isAr: _ar,
                    data: widget.appData,
                    onSave: widget.onSaveData,
                  ),
                ),
              ),
        ),
      if (MizanState.isFeatureOn(gs, 'debts_split'))
        (
          _ar ? 'تقسيم الفاتورة OCR' : 'Bill Split OCR',
          _ar ? 'مسح الفاتورة والترحيل للديون' : 'Scan receipt & split',
          Icons.call_split_rounded,
          MizanColors.emerald,
          () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => BillSplitScreen(
                    isAr: _ar,
                    data: widget.appData,
                    onSave: widget.onSaveData,
                  ),
                ),
              ),
        ),
      if (MizanState.isFeatureOn(gs, 'debts_split'))
        (
          _ar ? 'الديون والمستحقات' : 'Debts',
          _ar ? 'فلوس ليك وفلوس عليك' : 'Owed & payable',
          Icons.handshake_rounded,
          MizanColors.danger,
          () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => DebtsScreen(
                    isAr: _ar,
                    data: widget.appData,
                    onSave: widget.onSaveData,
                  ),
                ),
              ),
        ),
      if (MizanState.isFeatureOn(gs, 'simulator'))
        (
          _ar ? 'محاكي القرارات' : 'Simulator',
          _ar ? 'احسب تأثير أي شراء مسبقاً' : 'Test before you buy',
          Icons.calculate_rounded,
          const Color(0xFF4F46E5),
          () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => SimulatorScreen(isAr: _ar, data: widget.appData),
                ),
              ),
        ),
      if (MizanState.isFeatureOn(gs, 'savings_zakat'))
        (
          _ar ? 'الزكاة والأدوات' : 'Zakat & Tools',
          _ar ? 'نصاب الزكاة وساعات العمل' : 'Zakat & converters',
          Icons.volunteer_activism_rounded,
          const Color(0xFFD97706),
          () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ToolsScreen(
                    isAr: _ar,
                    data: widget.appData,
                    isPlus: _isPlus,
                    onRequirePlus: _openPlus,
                  ),
                ),
              ),
        ),
      (
        _ar ? 'الإعدادات والمظهر' : 'Settings & Theme',
        _ar ? 'نهاري/ليلي، اللغة، والأمان' : 'Light/Dark, Lang & PIN',
        Icons.settings_rounded,
        MizanColors.royalBlueDark,
        _openSettings,
      ),
      if (MizanState.isFeatureOn(gs, 'referrals'))
        (
          _ar ? 'دعوة الأصدقاء' : 'Referrals',
          _ar
              ? 'اكسب ${gs['referral_reward_days'] ?? 7} أيام Plus مجاناً'
              : 'Earn ${gs['referral_reward_days'] ?? 7} free Plus days',
          Icons.card_giftcard_rounded,
          MizanColors.emerald,
          () {
            final code = (widget.profile?['referral_code'] ?? 'MIZAN').toString();
            final days = gs['referral_reward_days'] ?? 7;
            Clipboard.setData(ClipboardData(text: code));
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  _ar
                      ? 'تم نسخ كود دعوتك ($code) — شاركه واكسب $days أيام Plus!'
                      : 'Copied referral code ($code) — earn $days free Plus days!',
                ),
              ),
            );
          },
        ),
      (
        _ar ? 'الخصوصية والدعم' : 'Privacy & Support',
        _ar ? 'السياسة الكاملة والتواصل' : 'Full policy & contact',
        Icons.verified_user_rounded,
        const Color(0xFF475569),
        () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => AboutLegalScreen(isAr: _ar, globalSettings: widget.globalSettings),
              ),
            ),
      ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 98),
      children: [
        Text(
          _ar ? 'مركز أدوات ميزان المالي' : 'Mizan Financial Hub',
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white),
        ),
        const SizedBox(height: 14),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.18,
          ),
          itemCount: cards.length,
          itemBuilder: (_, i) {
            final c = cards[i];
            return GestureDetector(
              onTap: c.$5,
              child: mizanCard(
                context,
                padding: const EdgeInsets.all(15),
                radius: 24,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        MizanGlossyIconTile(icon: c.$3, color: c.$4, size: 42, iconSize: 20),
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: widget.isDark ? MizanColors.charcoal : MizanColors.lightBg,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            _ar ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded,
                            size: 15,
                            color: MizanColors.fg(context),
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.$1,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          c.$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 10.8, color: muted),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
