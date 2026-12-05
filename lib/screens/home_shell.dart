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
    ('الأمان بالبصمة والهزّة', 'هزّ الموبايل هزّة خفيفة في أي وقت لتضبيب أرصدتك فوراً قدام أي حد.'),
  ];

  static const _tipsEn = [
    ('Small room. Real clarity.', 'Log spending as you go and let Mizan keep your Safe-to-Spend balance crystal clear.'),
    ('The 24-Hour Rule', 'Wait 24 hours before any impulse purchase — half the time you will realize you do not need it.'),
    ('Pay Yourself First', 'Set aside your monthly savings goal the moment your salary arrives.'),
    ('Watch Silent Leaks', 'Daily coffee and delivery add up fast over a year — check Analytics to spot them.'),
    ('No-Spend Day Challenge', 'Aim for two zero-spend days a week and watch your savings grow effortlessly.'),
    ('Shake to Blur', 'Gently shake your phone anytime to blur your balances instantly in public.'),
  ];

  bool get _isPlus => MizanState.isPlusUser(widget.profile);
  String get _cur => (widget.appData['settings']?['baseCurrency'] ?? 'EGP').toString();
  bool get _ar => widget.isAr;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 3), _setupAds);
    _refreshRates();
    _initQuickActions();
    _initShakeToHide();
    _tipTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      if (mounted) setState(() => _tipIndex = (_tipIndex + 1) % _tipsAr.length);
    });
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
          HapticFeedback.mediumImpact();
          setState(() => _hideBalances = !_hideBalances);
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
          onLoaded: () { if (mounted) setState(() => _bannerLoaded = true); },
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
    if (widget.globalSettings['ads_enabled_global'] == false || widget.globalSettings['ads_banner_enabled'] == false) return false;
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

  String _fmtRaw(num v, {bool decimals = false}) => '${decimals ? v.toStringAsFixed(2) : v.toStringAsFixed(0)} $_cur';

  void _openPlus() {
    Navigator.push(context, MaterialPageRoute(builder: (_) => PlusScreen(isAr: _ar, globalSettings: widget.globalSettings, onUpgraded: widget.onRefreshProfile)));
  }

  Future<void> _addTransaction({required String type, required double amount, required String category, required String notes, String? walletId}) async {
    final next = Map<String, dynamic>.from(widget.appData);
    final wallets = List<Map<String, dynamic>>.from(next['wallets'] ?? []);
    final txs = List<Map<String, dynamic>>.from(next['transactions'] ?? []);
    Map<String, dynamic>? targetWallet;
    for (final w in wallets) {
      if ('${w['id']}' == walletId) { targetWallet = w; break; }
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
          NotificationService.showInstant(title: _ar ? 'تجاوزت سقف ميزانية «$category»!' : 'Budget Exceeded: ${MizanState.tCat(category, false)}', body: '${spentNow.toStringAsFixed(0)} / ${cap.toStringAsFixed(0)} $_cur');
        } else if (spentNow >= cap * 0.8) {
          NotificationService.showInstant(title: _ar ? 'تنبيه ميزانية «$category» (80%)' : 'Budget Alert (80%): ${MizanState.tCat(category, false)}', body: '${spentNow.toStringAsFixed(0)} / ${cap.toStringAsFixed(0)} $_cur');
        }
      }
    }
  }

  Future<void> _toggleNoSpendToday() async {
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final next = Map<String, dynamic>.from(widget.appData);
    final list = List<String>.from(next['noSpendDays'] ?? []);
    if (list.contains(today)) list.remove(today);
    else { list.add(today); HapticFeedback.lightImpact(); }
    next['noSpendDays'] = list;
    await widget.onSaveData(next);
  }

  Future<void> _deleteTransactionWithUndo(Map<String, dynamic> tx) async {
    final backup = Map<String, dynamic>.from(widget.appData);
    final next = Map<String, dynamic>.from(widget.appData);
    final txs = List<Map<String, dynamic>>.from(next['transactions'] ?? [])..removeWhere((t) => t['id'] == tx['id']);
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
        action: SnackBarAction(label: _ar ? 'تراجع' : 'Undo', textColor: MizanColors.emerald, onPressed: () => widget.onSaveData(backup)),
      ),
    );
  }

  void _openAddSheet({bool startInAi = false}) {
    final wallets = List<Map<String, dynamic>>.from(widget.appData['wallets'] ?? []);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: widget.isDark ? MizanColors.darkSurface : Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (_) => AddTransactionSheet(
        isAr: _ar,
        isPlus: _isPlus,
        currency: _cur,
        wallets: wallets,
        globalSettings: widget.globalSettings,
        startInAiTab: startInAi,
        onRequirePlus: _openPlus,
        onSave: ({required type, required amount, required category, required notes, required walletId}) =>
            _addTransaction(type: type, amount: amount, category: category, notes: notes, walletId: walletId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final surface = isDark ? MizanColors.darkSurface : MizanColors.lightSurface;
    final border = isDark ? MizanColors.darkBorder : MizanColors.lightBorder;
    final muted = isDark ? MizanColors.mutedDark : MizanColors.mutedLight;
    final fullName = (widget.profile?['full_name'] ?? (_ar ? 'عمر' : 'Omar')).toString().split(' ').first;
    final streak = MizanState.calculateStreak(widget.appData);
    final hasAvatar = widget.localAvatarPath != null && File(widget.localAvatarPath!).existsSync();

    return Directionality(
      textDirection: _ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SettingsScreen(isAr: _ar, data: widget.appData, profile: widget.profile, isPlus: _isPlus, localAvatarPath: widget.localAvatarPath, onAvatarChanged: widget.onAvatarChanged, onSave: widget.onSaveData, onRequirePlus: _openPlus, onSignedOut: widget.onSignedOut))),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 21,
                            backgroundColor: MizanColors.emeraldSoft,
                            backgroundImage: hasAvatar ? FileImage(File(widget.localAvatarPath!)) : null,
                            child: hasAvatar ? null : Text(fullName.isNotEmpty ? fullName.substring(0, 1) : (_ar ? 'ع' : 'U'), style: const TextStyle(color: MizanColors.emerald, fontWeight: FontWeight.w700, fontSize: 16)),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_ar ? 'صباح الخير' : 'Good morning', style: TextStyle(fontSize: 11, color: muted)),
                              Row(
                                children: [
                                  Text(fullName, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                                  const SizedBox(width: 5),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(color: _isPlus ? MizanColors.goldBg : surface, borderRadius: BorderRadius.circular(6), border: Border.all(color: _isPlus ? MizanColors.gold.withOpacity(0.4) : border)),
                                    child: Text(_isPlus ? 'PLUS' : 'FREE', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: _isPlus ? MizanColors.gold : muted)),
                                  ),
                                  if (streak > 0) ...[
                                    const SizedBox(width: 5),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(color: MizanColors.emeraldSoft, borderRadius: BorderRadius.circular(6)),
                                      child: Text('🔥 $streak', style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: MizanColors.emerald)),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: border)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (widget.hasPendingSync)
                            const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Icon(Icons.cloud_off_rounded, size: 15, color: MizanColors.gold)),
                          InkWell(borderRadius: BorderRadius.circular(12), onTap: widget.onToggleLang, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), child: Text(_ar ? 'EN' : 'ع', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)))),
                          IconButton(visualDensity: VisualDensity.compact, constraints: const BoxConstraints(), padding: const EdgeInsets.all(6), icon: Icon(_hideBalances ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 17), onPressed: () => setState(() => _hideBalances = !_hideBalances)),
                          IconButton(visualDensity: VisualDensity.compact, constraints: const BoxConstraints(), padding: const EdgeInsets.all(6), icon: Icon(isDark ? Icons.wb_sunny_outlined : Icons.nightlight_outlined, size: 17, color: isDark ? MizanColors.gold : MizanColors.textLight), onPressed: widget.onToggleTheme),
                        ],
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
                SizedBox(height: _bannerAd!.size.height.toDouble(), width: _bannerAd!.size.width.toDouble(), child: AdWidget(ad: _bannerAd!)),
            ],
          ),
        ),

        bottomNavigationBar: Container(
          decoration: BoxDecoration(color: isDark ? MizanColors.charcoal : Colors.white, border: Border(top: BorderSide(color: border))),
          child: SafeArea(
            child: SizedBox(
              height: 64,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _navBtn(0, Icons.home_rounded, _ar ? 'الرئيسية' : 'Home'),
                  _navBtn(1, Icons.receipt_long_rounded, _ar ? 'المعاملات' : 'Activity'),
                  GestureDetector(
                    onTap: () => _openAddSheet(),
                    child: Container(
                      width: 50, height: 50,
                      decoration: BoxDecoration(color: MizanColors.royalBlue, shape: BoxShape.circle, boxShadow: [BoxShadow(color: MizanColors.royalBlue.withOpacity(0.35), blurRadius: 12, offset: const Offset(0, 4))]),
                      child: const Icon(Icons.add_rounded, color: Colors.white, size: 28),
                    ),
                  ),
                  _navBtn(2, Icons.auto_awesome_rounded, _ar ? 'الذكي AI' : 'Advisor'),
                  _navBtn(3, Icons.grid_view_rounded, _ar ? 'المزيد' : 'More'),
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
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22, color: active ? MizanColors.emerald : MizanColors.muted(context)),
            const SizedBox(height: 3),
            Text(label, style: TextStyle(fontSize: 10, fontWeight: active ? FontWeight.w700 : FontWeight.w500, color: active ? MizanColors.emerald : MizanColors.muted(context))),
          ],
        ),
      ),
    );
  }

  // ==================== TAB 0: HOME (WITH BLUR, MINI-CHART, RECENT TXS & ROTATING TIPS) ====================
  Widget _buildHomeTab(Color surface, Color border, Color muted) {
    final s = Map<String, dynamic>.from(widget.appData['settings'] ?? {});
    final now = DateTime.now();
    final todayIso = now.toIso8601String().substring(0, 10);
    final ym = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final monthlySal = (num.tryParse('${s['monthlyIncome'] ?? 0}') ?? 0).toDouble();
    final payday = (num.tryParse('${s['salaryPayday'] ?? 0}') ?? 0).toInt();
    final salaryDue = s['autoSalaryEnabled'] == true && monthlySal > 0 && payday > 0 && now.day >= payday && s['lastSalaryConfirmedMonth'] != ym && !_salarySnoozed;

    final rates = Map<String, dynamic>.from(widget.appData['marketRates'] ?? {});
    final prev = Map<String, dynamic>.from(widget.appData['prevMarketRates'] ?? rates);
    final presets = List<Map<String, dynamic>>.from(widget.appData['quickPresets'] ?? []);
    final recentTxs = List<Map<String, dynamic>>.from(widget.appData['transactions'] ?? []).take(4).toList();
    final isNoSpendToday = ((widget.appData['noSpendDays'] as List?) ?? []).contains(todayIso);

    final catMap = MizanState.monthlyCategoryTotals(widget.appData);
    final topCats = catMap.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final totalExp = catMap.values.fold(0.0, (a, b) => a + b);
    final tip = _ar ? _tipsAr[_tipIndex] : _tipsEn[_tipIndex];

    return RefreshIndicator(
      color: MizanColors.emerald,
      onRefresh: _refreshRates,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          if ((widget.globalSettings['announcement_text'] ?? '').toString().trim().isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: MizanColors.goldBg, borderRadius: BorderRadius.circular(14), border: Border.all(color: MizanColors.gold.withOpacity(0.45))),
              child: Row(children: [const Icon(Icons.notifications_active_outlined, size: 18, color: MizanColors.gold), const SizedBox(width: 8), Expanded(child: Text('${widget.globalSettings['announcement_text']}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Colors.white)))]),
            ),

          if (widget.adminNotifications.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: MizanColors.royalBlue.withOpacity(0.14), borderRadius: BorderRadius.circular(14), border: Border.all(color: MizanColors.royalBlue.withOpacity(0.4))),
              child: Row(children: [const Icon(Icons.campaign_rounded, size: 18, color: MizanColors.royalBlue), const SizedBox(width: 8), Expanded(child: Text('${widget.adminNotifications.first['title'] ?? ''}: ${widget.adminNotifications.first['message'] ?? ''}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)))]),
            ),

          GestureDetector(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => WrappedScreen(isAr: _ar, data: widget.appData))),
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: border)),
              child: Row(children: [Container(width: 7, height: 7, decoration: const BoxDecoration(color: MizanColors.emerald, shape: BoxShape.circle)), const SizedBox(width: 10), Expanded(child: Text(_ar ? 'ملخص الشهر جاهز. شوف الصورة كاملة.' : 'Your monthly summary is ready.', style: TextStyle(fontSize: 11, color: muted))), Icon(_ar ? Icons.chevron_left_rounded : Icons.chevron_right_rounded, size: 18, color: muted)]),
            ),
          ),

          if (salaryDue)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: MizanColors.emerald.withOpacity(0.1), borderRadius: BorderRadius.circular(18), border: Border.all(color: MizanColors.emerald.withOpacity(0.4))),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_ar ? 'تأكيد نزول المرتب الشهري' : 'Confirm Monthly Salary', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: MizanColors.emerald)),
                  const SizedBox(height: 4),
                  Text(_ar ? 'هل نزل مرتبك (${_fmtRaw(monthlySal)}) هذا الشهر؟' : 'Did your salary (${_fmtRaw(monthlySal)}) arrive?', style: const TextStyle(fontSize: 12)),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal, elevation: 0), onPressed: () async { await _addTransaction(type: 'income', amount: monthlySal, category: 'مرتب شهري', notes: _ar ? 'الراتب الشهري' : 'Monthly Salary', walletId: '${s['salaryWalletId'] ?? ''}'); final next = Map<String, dynamic>.from(widget.appData); final ns = Map<String, dynamic>.from(next['settings'] ?? {}); ns['lastSalaryConfirmedMonth'] = ym; next['settings'] = ns; await widget.onSaveData(next); }, child: Text(_ar ? 'نعم، نزل — أضفه' : 'Yes, add it', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)))),
                      const SizedBox(width: 8),
                      Expanded(child: OutlinedButton(onPressed: () => setState(() => _salarySnoozed = true), child: Text(_ar ? 'لسه متأخر' : 'Not yet', style: const TextStyle(fontSize: 11)))),
                    ],
                  ),
                ],
              ),
            ),

          // Hero Card with Native PrivacyBlur!
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [MizanColors.heroTop, MizanColors.heroBottom], begin: Alignment.topRight, end: Alignment.bottomLeft),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFF1E2D42)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_ar ? 'المتاح للصرف بأمان' : 'Safe to spend', style: const TextStyle(fontSize: 12, color: MizanColors.mutedDark)),
                const SizedBox(height: 6),
                PrivacyBlur(
                  hidden: _hideBalances,
                  child: Directionality(textDirection: TextDirection.ltr, child: Text(_fmtRaw(MizanState.safeToSpend(widget.appData), decimals: true), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: Colors.white))),
                ),
                const SizedBox(height: 4),
                Text(_ar ? 'بعد الالتزامات والادخار المحجوز' : 'After commitments & reserved savings', style: const TextStyle(fontSize: 11, color: MizanColors.mutedDark)),
                const Divider(color: Colors.white12, height: 26),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _kpi(_ar ? 'إجمالي السيولة' : 'Total funds', _fmtRaw(MizanState.totalBalance(widget.appData)), Colors.white),
                    _kpi(_ar ? 'مصاريف الشهر' : 'Spent this month', _fmtRaw(MizanState.monthlyExpenses(widget.appData)), Colors.white),
                    _kpi(_ar ? 'التوازن المالي' : 'Balance score', '${MizanState.balanceScore(widget.appData)} / 100', MizanColors.emerald, blurable: false),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 4 Quick Actions
          Row(
            children: [
              _quickAction(Icons.add_circle_outline_rounded, _ar ? 'إضافة' : 'Add', MizanColors.emerald, surface, border, () => _openAddSheet()),
              const SizedBox(width: 8),
              _quickAction(Icons.pie_chart_outline_rounded, _ar ? 'التحليلات' : 'Analytics', MizanColors.royalBlue, surface, border, () => Navigator.push(context, MaterialPageRoute(builder: (_) => AnalyticsScreen(data: widget.appData, isPlus: _isPlus, onRequirePlus: _openPlus, onSave: widget.onSaveData)))),
              const SizedBox(width: 8),
              _quickAction(Icons.account_balance_wallet_outlined, _ar ? 'المحافظ' : 'Wallets', const Color(0xFF38BDF8), surface, border, () => Navigator.push(context, MaterialPageRoute(builder: (_) => WalletsScreen(isAr: _ar, data: widget.appData, onSave: widget.onSaveData)))),
              const SizedBox(width: 8),
              _quickAction(Icons.calculate_outlined, _ar ? 'المحاكي' : 'Simulator', MizanColors.gold, surface, border, () => Navigator.push(context, MaterialPageRoute(builder: (_) => SimulatorScreen(isAr: _ar, data: widget.appData)))),
            ],
          ),
          const SizedBox(height: 12),

          // No-Spend Challenge + Quick Presets
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                ActionChip(
                  avatar: Icon(isNoSpendToday ? Icons.check_circle_rounded : Icons.eco_outlined, size: 16, color: MizanColors.emerald),
                  label: Text(isNoSpendToday ? (_ar ? 'يوم بدون صرف ✓' : 'No-Spend Day ✓') : (_ar ? 'تحدي: يوم بدون صرف' : 'No-Spend Day'), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: MizanColors.emerald)),
                  backgroundColor: MizanColors.emeraldSoft.withOpacity(0.25),
                  side: BorderSide(color: MizanColors.emerald.withOpacity(0.4)),
                  onPressed: _toggleNoSpendToday,
                ),
                const SizedBox(width: 8),
                ...presets.map((p) => Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: ActionChip(
                    label: Text('${MizanState.tCat('${p['label']}', _ar)} · ${p['amount']} $_cur', style: const TextStyle(fontSize: 11)),
                    backgroundColor: surface,
                    side: BorderSide(color: border),
                    onPressed: () async {
                      await _addTransaction(type: 'expense', amount: (num.tryParse('${p['amount']}') ?? 0).toDouble(), category: '${p['category']}', notes: MizanState.tCat('${p['label']}', _ar));
                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_ar ? 'تم تسجيل ${p['label']} ✓' : 'Logged ${MizanState.tCat('${p['label']}', false)} ✓')));
                    },
                  ),
                )),
              ],
            ),
          ),

          // HOME ANALYTICS & MINI SPENDING BARS CARD
          const SizedBox(height: 18),
          mizanCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(_ar ? 'إحصائيات مصاريف الشهر' : 'Monthly Spending Insights', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                    GestureDetector(
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AnalyticsScreen(data: widget.appData, isPlus: _isPlus, onRequirePlus: _openPlus, onSave: widget.onSaveData))),
                      child: Text(_ar ? 'التفاصيل ←' : 'Details →', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: MizanColors.emerald)),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (topCats.isEmpty)
                  Text(_ar ? 'سجّل أول مصروف لعرض الرسوم البيانية والإحصائيات هنا.' : 'Log your first expense to see live spending charts here.', style: TextStyle(fontSize: 12, color: muted))
                else
                  ...topCats.take(3).map((e) {
                    final pct = totalExp > 0 ? (e.value / totalExp).clamp(0.0, 1.0) : 0.0;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(MizanState.tCat(e.key, _ar), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                              PrivacyBlur(hidden: _hideBalances, child: Text('${e.value.toStringAsFixed(0)} $_cur (${(pct * 100).round()}%)', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: MizanColors.emerald))),
                            ],
                          ),
                          const SizedBox(height: 5),
                          LinearProgressIndicator(value: pct, minHeight: 7, backgroundColor: border, color: MizanColors.emerald, borderRadius: BorderRadius.circular(8)),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),

          // RECENT TRANSACTIONS ON HOME SCREEN
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(_ar ? 'آخر المعاملات' : 'Recent Transactions', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              GestureDetector(
                onTap: () => setState(() => _tabIndex = 1),
                child: Text(_ar ? 'عرض الكل ←' : 'View all →', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: MizanColors.emerald)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (recentTxs.isEmpty)
            mizanCard(context, child: Text(_ar ? 'لا توجد معاملات مسجلة بعد — اضغط على + لإضافة أول معاملة.' : 'No transactions yet — tap + to log your first entry.', style: TextStyle(fontSize: 12, color: muted)))
          else
            ...recentTxs.map((t) {
              final isInc = t['type'] == 'income';
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: border)),
                child: Row(
                  children: [
                    CategoryIconBadge(category: '${t['category'] ?? ''}', isIncome: isInc),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${t['notes'] ?? MizanState.tCat('${t['category']}', _ar)}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)), Text('${t['date']} · ${MizanState.tWallet('${t['walletName'] ?? 'كاش'}', _ar)}', style: TextStyle(fontSize: 11, color: muted))])),
                    PrivacyBlur(
                      hidden: _hideBalances,
                      child: Directionality(textDirection: TextDirection.ltr, child: Text('${isInc ? '+' : '−'} ${(num.tryParse('${t['amount'] ?? 0}') ?? 0).toStringAsFixed(0)} $_cur', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: isInc ? MizanColors.emerald : null))),
                    ),
                  ],
                ),
              );
            }),

          // Market Pulse
          if (MizanState.isFeatureOn(widget.globalSettings, 'live_rates')) ...[
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(_ar ? 'نبض السوق' : 'Market pulse', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                GestureDetector(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AssetsPortfolioScreen(isAr: _ar, data: widget.appData, isPlus: _isPlus, onRequirePlus: _openPlus, onSave: widget.onSaveData))),
                  child: Text(_ar ? 'أصولي والذهب ←' : 'My assets →', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: MizanColors.emerald)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            GridView.count(
              shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 1.55,
              children: [
                _marketTile(_ar ? 'ذهب 21 / جم' : 'Gold 21K / g', (rates['gold21Egp'] ?? 4650).toDouble(), (prev['gold21Egp'] ?? 4650).toDouble(), Icons.layers_rounded, MizanColors.gold, isGold: true, surface: surface, border: border),
                _marketTile(_ar ? 'ذهب 24 / جم' : 'Gold 24K / g', (rates['gold24Egp'] ?? 5314).toDouble(), (prev['gold24Egp'] ?? 5314).toDouble(), Icons.layers_rounded, MizanColors.gold, isGold: true, surface: surface, border: border),
                _marketTile(_ar ? 'الدولار' : 'US dollar', (rates['usdEgp'] ?? 50.8).toDouble(), (prev['usdEgp'] ?? 50.8).toDouble(), Icons.attach_money_rounded, MizanColors.emerald, surface: surface, border: border),
                _marketTile(_ar ? 'اليورو' : 'Euro', (rates['eurEgp'] ?? 53.6).toDouble(), (prev['eurEgp'] ?? 53.6).toDouble(), Icons.euro_rounded, MizanColors.royalBlue, surface: surface, border: border),
              ],
            ),
          ],

          // AUTO-ROTATING CALM TIP CARD (Changes every 12 seconds!)
          const SizedBox(height: 16),
          mizanCard(
            context,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 500),
              child: Column(
                key: ValueKey('tip_$_tipIndex'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [const Icon(Icons.spa_outlined, size: 16, color: MizanColors.emerald), const SizedBox(width: 6), Text(_ar ? 'خطوة أهدى النهارده' : 'A calmer next step', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: MizanColors.emerald))]),
                  const SizedBox(height: 6),
                  Text(tip.$1, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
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
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: MizanColors.goldBg, borderRadius: BorderRadius.circular(20), border: Border.all(color: MizanColors.gold.withOpacity(0.4))),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('MIZAN PLUS', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: MizanColors.gold, letterSpacing: 1.0)),
                          const SizedBox(height: 4),
                          Text(_ar ? 'مساحة أكبر لفهم فلوسك.' : 'More clarity for your money.', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white)),
                          Text(_ar ? 'توقّع آخر الشهر، كاشف التسريب، محفظة الذهب، وبدون إعلانات.' : 'Cashflow forecast, leak detector, gold portfolio, and ad-free.', style: const TextStyle(fontSize: 11, color: Colors.white70)),
                        ],
                      ),
                    ),
                    Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), decoration: BoxDecoration(color: MizanColors.gold, borderRadius: BorderRadius.circular(12)), child: Text(_ar ? 'اكتشف Plus' : 'Explore', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: MizanColors.charcoal))),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _quickAction(IconData icon, String label, Color accent, Color surface, Color border, VoidCallback onTap) => Expanded(
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: border)),
        child: Column(children: [Icon(icon, size: 20, color: accent), const SizedBox(height: 6), Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600))]),
      ),
    ),
  );

  Widget _kpi(String t, String v, Color valColor, {bool blurable = true}) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(t, style: const TextStyle(fontSize: 10, color: MizanColors.mutedDark)),
      const SizedBox(height: 3),
      PrivacyBlur(hidden: blurable && _hideBalances, child: Directionality(textDirection: TextDirection.ltr, child: Text(v, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: valColor)))),
    ],
  );

  Widget _marketTile(String title, double val, double prev, IconData icon, Color accent, {bool isGold = false, required Color surface, required Color border}) {
    final diff = val - prev;
    final bg = diff > 0.01 ? MizanColors.emerald.withOpacity(0.08) : diff < -0.01 ? MizanColors.danger.withOpacity(0.08) : surface;
    final bdr = diff > 0.01 ? MizanColors.emerald.withOpacity(0.5) : diff < -0.01 ? MizanColors.danger.withOpacity(0.5) : isGold ? MizanColors.gold.withOpacity(0.35) : border;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(18), border: Border.all(color: bdr)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(title, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: isGold ? MizanColors.gold : MizanColors.muted(context))), Icon(icon, size: 17, color: accent)]),
          Directionality(textDirection: TextDirection.ltr, child: Text('${val.toStringAsFixed(val > 100 ? 0 : 2)} EGP', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: isGold ? MizanColors.gold : null))),
          Text(diff > 0.01 ? (_ar ? '▲ مرتفع' : '▲ Up') : diff < -0.01 ? (_ar ? '▼ منخفض' : '▼ Down') : (_ar ? 'سعر مباشر' : 'Live rate'), style: TextStyle(fontSize: 10, color: diff > 0.01 ? MizanColors.emerald : diff < -0.01 ? MizanColors.danger : MizanColors.muted(context))),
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
      if (q.isNotEmpty && !'${t['notes']} ${t['category']}'.toLowerCase().contains(q)) return false;
      return true;
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      children: [
        Text(_ar ? 'كل حركة، واضحة.' : 'Your activity.', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        TextField(controller: _searchCtrl, onChanged: (_) => setState(() {}), decoration: InputDecoration(hintText: _ar ? 'ابحث في معاملاتك...' : 'Search transactions...', prefixIcon: const Icon(Icons.search_rounded, size: 19))),
        const SizedBox(height: 10),
        Row(children: [_filterChip('all', _ar ? 'الكل' : 'All'), const SizedBox(width: 8), _filterChip('expense', _ar ? 'مصروف' : 'Expense'), const SizedBox(width: 8), _filterChip('income', _ar ? 'دخل' : 'Income')]),
        const SizedBox(height: 14),
        if (txs.isEmpty) mizanCard(context, padding: const EdgeInsets.all(28), child: Column(children: [Icon(Icons.receipt_long_outlined, size: 32, color: muted), const SizedBox(height: 8), Text(_ar ? 'لا توجد معاملات مسجلة بعد.' : 'No transactions yet.', style: TextStyle(fontSize: 13, color: muted))])),
        ...txs.map((t) {
          final isInc = t['type'] == 'income';
          return Dismissible(
            key: Key('${t['id']}'),
            direction: DismissDirection.endToStart,
            background: Container(margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.symmetric(horizontal: 20), alignment: Alignment.centerLeft, decoration: BoxDecoration(color: MizanColors.danger, borderRadius: BorderRadius.circular(16)), child: const Icon(Icons.delete_outline, color: Colors.white)),
            onDismissed: (_) => _deleteTransactionWithUndo(t),
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: border)),
              child: Row(
                children: [
                  CategoryIconBadge(category: '${t['category'] ?? ''}', isIncome: isInc),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${t['notes'] ?? MizanState.tCat('${t['category']}', _ar)}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)), Text('${t['date']} · ${MizanState.tWallet('${t['walletName'] ?? 'كاش'}', _ar)}', style: TextStyle(fontSize: 11, color: muted))])),
                  PrivacyBlur(hidden: _hideBalances, child: Directionality(textDirection: TextDirection.ltr, child: Text('${isInc ? '+' : '−'} ${(num.tryParse('${t['amount'] ?? 0}') ?? 0).toStringAsFixed(2)} $_cur', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: isInc ? MizanColors.emerald : null)))),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _filterChip(String key, String label) {
    final active = _txFilter == key;
    return ChoiceChip(label: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: active ? MizanColors.emerald : null)), selected: active, selectedColor: MizanColors.emeraldSoft, onSelected: (_) => setState(() => _txFilter = key));
  }

  // ==================== TAB 2: AI ADVISOR ====================
  Widget _buildAdvisorTab(Color surface, Color border, Color muted) {
    if (!MizanState.isFeatureOn(widget.globalSettings, 'ai_advisor')) {
      return Center(child: Text(_ar ? 'المستشار الذكي متوقف مؤقتاً من الإدارة.' : 'AI Advisor is temporarily paused.', style: TextStyle(color: muted)));
    }
    if (!_isPlus) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(width: 68, height: 68, decoration: BoxDecoration(color: MizanColors.emeraldSoft, borderRadius: BorderRadius.circular(20)), child: const Icon(Icons.lock_outline_rounded, color: MizanColors.emerald, size: 32)),
            const SizedBox(height: 18),
            Text(_ar ? 'وضوح أكثر مع Plus.' : 'More clarity with Plus.', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(_ar ? 'المستشار المالي الذكي يحلل مصاريفك ويجاوبك بكلام بسيط. متاح لمشتركي Mizan Plus.' : 'Your AI Financial Advisor analyzes your spending. Available on Mizan Plus.', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.5, color: muted)),
            const SizedBox(height: 22),
            SizedBox(width: double.infinity, height: 50, child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: MizanColors.gold, foregroundColor: MizanColors.charcoal, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))), onPressed: _openPlus, child: Text(_ar ? 'اكتشف Mizan Plus' : 'Explore Mizan Plus', style: const TextStyle(fontWeight: FontWeight.w700)))),
          ],
        ),
      );
    }

    final quickQs = _ar ? ['أقدر أصرف كام النهارده؟', 'إيه أكتر حاجة بصرف عليها؟', 'إزاي أوفر 20% من دخلي؟'] : ['How much can I spend today?', 'Where does my money go?', 'How can I save 20%?'];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_ar ? 'نفهمها سوا.' : 'Your money, explained.', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
          Text(_ar ? 'اسأل عن مصروفك وخططك، بكلام بسيط.' : 'Ask about your spending and goals.', style: TextStyle(fontSize: 12, color: muted)),
          const SizedBox(height: 12),
          if (_chatMsgs.isEmpty) Wrap(spacing: 8, runSpacing: 8, children: quickQs.map((q) => ActionChip(label: Text(q, style: const TextStyle(fontSize: 11)), backgroundColor: surface, side: BorderSide(color: border), onPressed: () { _chatCtrl.text = q; _sendChat(); })).toList()),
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
                    margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: isUser ? MizanColors.emeraldSoft : surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: isUser ? MizanColors.emerald.withOpacity(0.4) : border)),
                    child: Text(m['text'] ?? '', style: TextStyle(fontSize: 12.5, height: 1.5, color: isUser ? Colors.white : null)),
                  ),
                );
              },
            ),
          ),
          Row(
            children: [
              Expanded(child: TextField(controller: _chatCtrl, decoration: InputDecoration(hintText: _ar ? 'اكتب سؤالك هنا...' : 'Ask anything...'))),
              const SizedBox(width: 8),
              SizedBox(
                height: 48, width: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(padding: EdgeInsets.zero, backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  onPressed: _chatBusy ? null : _sendChat,
                  child: _chatBusy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: MizanColors.charcoal)) : const Icon(Icons.send_rounded, size: 20),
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
    setState(() { _chatMsgs.add({'role': 'user', 'text': q}); _chatBusy = true; });
    final reply = await MizanBackend.askAiAdvisor(prompt: q, lang: _ar ? 'ar' : 'en', contextData: {'balance': MizanState.totalBalance(widget.appData), 'expenses': MizanState.monthlyExpenses(widget.appData), 'safeToSpend': MizanState.safeToSpend(widget.appData)});
    if (mounted) setState(() { _chatMsgs.add({'role': 'ai', 'text': reply}); _chatBusy = false; });
  }

  // ==================== TAB 3: HUB ====================
  Widget _buildHubTab(Color surface, Color border, Color muted) {
    final country = (widget.profile?['country'] ?? 'مصر').toString();
    final gs = widget.globalSettings;
    final cards = <(String, String, IconData, Color, VoidCallback)>[
      if (MizanState.isFeatureOn(gs, 'travel_budgets'))
        (_ar ? 'التحليلات والميزانية' : 'Analytics & Budgets', _ar ? 'رسوم بيانية وتقويم حراري' : 'Charts, heatmap & limits', Icons.pie_chart_rounded, MizanColors.royalBlue, () => Navigator.push(context, MaterialPageRoute(builder: (_) => AnalyticsScreen(data: widget.appData, isPlus: _isPlus, onRequirePlus: _openPlus, onSave: widget.onSaveData)))),
      if (MizanState.isFeatureOn(gs, 'referrals'))
        (_ar ? 'دعوة الأصدقاء' : 'Referrals', _ar ? 'اكسب ${gs['referral_reward_days'] ?? 7} أيام Plus مجاناً' : 'Earn ${gs['referral_reward_days'] ?? 7} free Plus days', Icons.card_giftcard_rounded, MizanColors.emerald, () {
          final code = (widget.profile?['referral_code'] ?? 'MIZAN').toString();
          final days = gs['referral_reward_days'] ?? 7;
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_ar ? 'كود دعوتك: $code — شاركه واكسب $days أيام Plus!' : 'Your referral code: $code — earn $days free Plus days!')));
        }),
      (_ar ? 'محفظة الذهب والعملات' : 'Gold & FX Assets', _ar ? 'قيمة أصولك وربحك لحظياً' : 'Live gold & FX value', Icons.layers_rounded, MizanColors.gold, () => Navigator.push(context, MaterialPageRoute(builder: (_) => AssetsPortfolioScreen(isAr: _ar, data: widget.appData, isPlus: _isPlus, onRequirePlus: _openPlus, onSave: widget.onSaveData)))),
      if (MizanState.isFeatureOn(gs, 'wallets'))
        (_ar ? 'المحافظ والتحويل' : 'Wallets', _ar ? 'البنوك والتحويل الداخلي' : 'Banks & transfers', Icons.account_balance_wallet_rounded, MizanColors.emerald, () => Navigator.push(context, MaterialPageRoute(builder: (_) => WalletsScreen(isAr: _ar, data: widget.appData, onSave: widget.onSaveData)))),
      if (MizanState.isFeatureOn(gs, 'debts_split'))
        (_ar ? 'تقسيم الفاتورة' : 'Bill Split', _ar ? 'مسح الفاتورة والترحيل للديون' : 'Scan receipt & split', Icons.call_split_rounded, const Color(0xFF38BDF8), () => Navigator.push(context, MaterialPageRoute(builder: (_) => BillSplitScreen(isAr: _ar, data: widget.appData, onSave: widget.onSaveData)))),
      if (MizanState.isFeatureOn(gs, 'debts_split'))
        (_ar ? 'الديون والمستحقات' : 'Debts', _ar ? 'فلوس ليك وعليك' : 'Owed & payable', Icons.handshake_outlined, MizanColors.danger, () => Navigator.push(context, MaterialPageRoute(builder: (_) => DebtsScreen(isAr: _ar, data: widget.appData, onSave: widget.onSaveData)))),
      if (MizanState.isFeatureOn(gs, 'obligations'))
        (_ar ? 'الأقساط والاشتراكات' : 'Obligations', _ar ? 'تعديل الأسعار وإضافة مخصص' : 'Editable & custom subs', Icons.subscriptions_rounded, MizanColors.royalBlue, () => Navigator.push(context, MaterialPageRoute(builder: (_) => ObligationsScreen(isAr: _ar, data: widget.appData, globalSettings: widget.globalSettings, country: country, isPlus: _isPlus, onRequirePlus: _openPlus, onSave: widget.onSaveData)))),
      if (MizanState.isFeatureOn(gs, 'tools_gameya') || MizanState.isFeatureOn(gs, 'savings_zakat'))
        (_ar ? 'الأهداف والجمعيات' : 'Goals & Gam\'eya', _ar ? 'ادخار وموعد قبض دورك' : 'Savings & payouts', Icons.groups_rounded, const Color(0xFF38BDF8), () => Navigator.push(context, MaterialPageRoute(builder: (_) => SavingsScreen(isAr: _ar, data: widget.appData, onSave: widget.onSaveData)))),
      if (MizanState.isFeatureOn(gs, 'simulator'))
        (_ar ? 'المحاكي المالي' : 'Simulator', _ar ? 'قبل ما تشتري' : 'Before you buy', Icons.calculate_rounded, const Color(0xFFA78BFA), () => Navigator.push(context, MaterialPageRoute(builder: (_) => SimulatorScreen(isAr: _ar, data: widget.appData)))),
      if (MizanState.isFeatureOn(gs, 'savings_zakat'))
        (_ar ? 'الأدوات والزكاة' : 'Tools & Zakat', _ar ? 'الزكاة وساعات العمل' : 'Zakat & converters', Icons.volunteer_activism_rounded, MizanColors.gold, () => Navigator.push(context, MaterialPageRoute(builder: (_) => ToolsScreen(isAr: _ar, data: widget.appData, isPlus: _isPlus, onRequirePlus: _openPlus)))),
      (_ar ? 'الإعدادات والتصدير' : 'Settings', _ar ? 'حسابي والأمان والـ PDF' : 'Account, security & PDF', Icons.settings_rounded, muted, () => Navigator.push(context, MaterialPageRoute(builder: (_) => SettingsScreen(isAr: _ar, data: widget.appData, profile: widget.profile, isPlus: _isPlus, localAvatarPath: widget.localAvatarPath, onAvatarChanged: widget.onAvatarChanged, onSave: widget.onSaveData, onRequirePlus: _openPlus, onSignedOut: widget.onSignedOut)))),
      (_ar ? 'عن التطبيق والخصوصية' : 'About & Privacy', _ar ? 'السياسة الكاملة والدعم' : 'Full policy & support', Icons.info_outline_rounded, muted, () => Navigator.push(context, MaterialPageRoute(builder: (_) => AboutLegalScreen(isAr: _ar, globalSettings: widget.globalSettings)))),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      children: [
        Text(_ar ? 'كل حاجة في مكانها.' : 'Everything in balance.', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
        const SizedBox(height: 14),
        GridView.builder(
          shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 1.3),
          itemCount: cards.length,
          itemBuilder: (_, i) {
            final c = cards[i];
            return InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: c.$5,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: border)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(width: 38, height: 38, decoration: BoxDecoration(color: c.$4.withOpacity(0.14), borderRadius: BorderRadius.circular(12)), child: Icon(c.$3, color: c.$4, size: 20)),
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(c.$1, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)), const SizedBox(height: 2), Text(c.$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10.5, color: muted))]),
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
