import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:image_picker/image_picker.dart';
import '../core/models/mizan_state.dart';
import '../core/services/admob_service.dart';
import '../core/services/mizan_backend.dart';
import '../core/theme/mizan_theme.dart';
import '../widgets/mizan_badges.dart';
import 'sub_screens.dart';

class HomeShell extends StatefulWidget {
  final bool isDark;
  final bool isAr;
  final VoidCallback onToggleTheme;
  final VoidCallback onToggleLang;
  final Map<String, dynamic> globalSettings;
  final Map<String, dynamic>? profile;
  final Map<String, dynamic> appData;
  final Future<void> Function(Map<String, dynamic>) onSaveData;
  final VoidCallback onSignedOut;

  const HomeShell({
    super.key,
    required this.isDark,
    required this.isAr,
    required this.onToggleTheme,
    required this.onToggleLang,
    required this.globalSettings,
    required this.profile,
    required this.appData,
    required this.onSaveData,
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

  bool get _isPlus => (widget.profile?['plan'] ?? 'free') == 'plus';
  String get _cur => (widget.appData['settings']?['baseCurrency'] ?? 'EGP').toString();
  bool get _ar => widget.isAr;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 3), _setupAds);
    _refreshRates();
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

  Future<void> _refreshRates() async {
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
    super.dispose();
  }

  String _fmt(num v, {bool decimals = false}) {
    if (_hideBalances) return '•••••';
    final s = decimals ? v.toStringAsFixed(2) : v.toStringAsFixed(0);
    return '$s $_cur';
  }

  Future<void> _addTransaction({required String type, required double amount, required String category, required String notes}) async {
    final next = Map<String, dynamic>.from(widget.appData);
    final wallets = List<Map<String, dynamic>>.from(next['wallets'] ?? []);
    final txs = List<Map<String, dynamic>>.from(next['transactions'] ?? []);
    final wId = wallets.isNotEmpty ? wallets.first['id'] : 'w_cash';
    if (wallets.isNotEmpty) {
      final bal = (num.tryParse('${wallets.first['balance'] ?? 0}') ?? 0).toDouble();
      wallets.first['balance'] = bal + (type == 'income' ? amount : -amount);
    }
    txs.insert(0, {
      'id': 'tx_${DateTime.now().millisecondsSinceEpoch}',
      'type': type,
      'amount': amount,
      'currency': _cur,
      'walletId': wId,
      'walletName': wallets.isNotEmpty ? wallets.first['name'] : 'كاش',
      'category': category,
      'date': DateTime.now().toIso8601String().substring(0, 10),
      'notes': notes,
    });
    next['wallets'] = wallets;
    next['transactions'] = txs;
    await widget.onSaveData(next);
  }

  Future<void> _scanReceiptQuick() async {
    final img = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 70);
    if (img == null) return;
    final b64 = base64Encode(await img.readAsBytes());
    final parsed = await MizanBackend.parseAiEntry(imageBase64: b64);
    if (parsed != null && mounted) {
      _openAddSheet(
        initialAmt: '${parsed['amount'] ?? ''}',
        initialNote: '${parsed['note'] ?? ''}',
      );
    }
  }

  void _openAddSheet({String initialAmt = '', String initialNote = ''}) {
    final amtCtrl = TextEditingController(text: initialAmt);
    final noteCtrl = TextEditingController(text: initialNote);
    String type = 'expense';
    String cat = 'أكل وشرب';
    final cats = ['أكل وشرب', 'قهوة', 'مواصلات', 'مشتريات البيت', 'فواتير', 'مرتب شهري', 'أخرى'];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: widget.isDark ? MizanColors.darkSurface : Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Directionality(
          textDirection: _ar ? TextDirection.rtl : TextDirection.ltr,
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4)))),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(_ar ? 'إضافة معاملة' : 'Add transaction', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    IconButton(
                      icon: const Icon(Icons.document_scanner_outlined, color: MizanColors.emerald),
                      onPressed: () async {
                        final img = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 70);
                        if (img == null) return;
                        final b64 = base64Encode(await img.readAsBytes());
                        final parsed = await MizanBackend.parseAiEntry(imageBase64: b64);
                        if (parsed != null) {
                          amtCtrl.text = '${parsed['amount'] ?? ''}';
                          noteCtrl.text = '${parsed['note'] ?? ''}';
                          setS(() {});
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // Segmented Type Toggle
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: widget.isDark ? MizanColors.charcoal : MizanColors.lightBg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setS(() => type = 'expense'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(color: type == 'expense' ? MizanColors.darkSurface2 : Colors.transparent, borderRadius: BorderRadius.circular(10)),
                            alignment: Alignment.center,
                            child: Text(_ar ? 'مصروف' : 'Expense', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: type == 'expense' ? Colors.white : MizanColors.mutedDark)),
                          ),
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setS(() => type = 'income'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(color: type == 'income' ? MizanColors.emeraldSoft : Colors.transparent, borderRadius: BorderRadius.circular(10)),
                            alignment: Alignment.center,
                            child: Text(_ar ? 'دخل' : 'Income', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: type == 'income' ? MizanColors.emerald : MizanColors.mutedDark)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: amtCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
                  decoration: InputDecoration(hintText: '0.00', suffixText: _cur),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: cats.map((c) => ChoiceChip(
                    label: Text(c, style: const TextStyle(fontSize: 11)),
                    selected: cat == c,
                    selectedColor: MizanColors.emeraldSoft,
                    onSelected: (_) => setS(() => cat = c),
                  )).toList(),
                ),
                const SizedBox(height: 12),
                TextField(controller: noteCtrl, decoration: InputDecoration(hintText: _ar ? 'ملاحظة (مثال: قهوة الصبح)' : 'Note (e.g. Morning coffee)')),
                const SizedBox(height: 16),
                SizedBox(
                  height: 50,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                    onPressed: () async {
                      final amt = double.tryParse(amtCtrl.text) ?? 0;
                      if (amt <= 0) return;
                      await _addTransaction(type: type, amount: amt, category: cat, notes: noteCtrl.text.trim().isEmpty ? cat : noteCtrl.text.trim());
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: Text(type == 'income' ? (_ar ? 'تسجيل الدخل' : 'Save Income') : (_ar ? 'تسجيل المصروف' : 'Save Expense'), style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ),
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
    final fullName = (widget.profile?['full_name'] ?? (_ar ? 'عمر' : 'Omar')).toString().split(' ').first;

    return Directionality(
      textDirection: _ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              // Exact Figma Top Header
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SettingsScreen(data: widget.appData, onSave: widget.onSaveData, onSignedOut: widget.onSignedOut))),
                      child: Row(
                        children: [
                          Container(
                            width: 42, height: 42,
                            decoration: BoxDecoration(color: MizanColors.emeraldSoft, borderRadius: BorderRadius.circular(14)),
                            alignment: Alignment.center,
                            child: Text(fullName.isNotEmpty ? fullName.substring(0, 1) : 'ع', style: const TextStyle(color: MizanColors.emerald, fontWeight: FontWeight.w700, fontSize: 16)),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_ar ? 'صباح الخير' : 'Good morning', style: TextStyle(fontSize: 11, color: muted)),
                              Row(
                                children: [
                                  Text(fullName, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(color: _isPlus ? MizanColors.goldBg : surface, borderRadius: BorderRadius.circular(6), border: Border.all(color: _isPlus ? MizanColors.gold.withOpacity(0.4) : border)),
                                    child: Text(_isPlus ? 'PLUS' : 'FREE', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: _isPlus ? MizanColors.gold : muted)),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    // Top Action Pill (Lang + Hide + Theme)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: border)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: widget.onToggleLang,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              child: Text(_ar ? 'EN' : 'ع', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                            ),
                          ),
                          IconButton(visualDensity: VisualDensity.compact, constraints: const BoxConstraints(), padding: const EdgeInsets.all(6), icon: Icon(_hideBalances ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 17), onPressed: () => setState(() => _hideBalances = !_hideBalances)),
                          IconButton(visualDensity: VisualDensity.compact, constraints: const BoxConstraints(), padding: const EdgeInsets.all(6), icon: Icon(isDark ? Icons.wb_sunny_outlined : Icons.nightlight_outlined, size: 17, color: isDark ? MizanColors.gold : null), onPressed: widget.onToggleTheme),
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

              if (_bannerLoaded && _bannerAd != null && !_isPlus)
                SizedBox(height: _bannerAd!.size.height.toDouble(), width: _bannerAd!.size.width.toDouble(), child: AdWidget(ad: _bannerAd!)),
            ],
          ),
        ),

        // Exact Figma Clean Flat Bottom Navigation Bar with Elevated Royal Blue '+'
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: isDark ? MizanColors.charcoal : Colors.white,
            border: Border(top: BorderSide(color: border)),
          ),
          child: SafeArea(
            child: SizedBox(
              height: 64,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _navBtn(0, Icons.home_rounded, _ar ? 'الرئيسية' : 'Home'),
                  _navBtn(1, Icons.receipt_long_rounded, _ar ? 'المعاملات' : 'Activity'),
                  GestureDetector(
                    onTap: _openAddSheet,
                    child: Container(
                      width: 50, height: 50,
                      decoration: BoxDecoration(
                        color: MizanColors.royalBlue,
                        shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: MizanColors.royalBlue.withOpacity(0.35), blurRadius: 12, offset: const Offset(0, 4))],
                      ),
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
            Icon(icon, size: 22, color: active ? MizanColors.emerald : MizanColors.mutedDark),
            const SizedBox(height: 3),
            Text(label, style: TextStyle(fontSize: 10, fontWeight: active ? FontWeight.w700 : FontWeight.w500, color: active ? MizanColors.emerald : MizanColors.mutedDark)),
          ],
        ),
      ),
    );
  }

  // ==================== TAB 0: EXACT FIGMA HOME ====================
  Widget _buildHomeTab(Color surface, Color border, Color muted) {
    final s = Map<String, dynamic>.from(widget.appData['settings'] ?? {});
    final now = DateTime.now();
    final ym = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final monthlySal = (num.tryParse('${s['monthlyIncome'] ?? 0}') ?? 0).toDouble();
    final payday = (num.tryParse('${s['salaryPayday'] ?? 0}') ?? 0).toInt();
    final salaryDue = s['autoSalaryEnabled'] == true && monthlySal > 0 && payday > 0 && now.day >= payday && s['lastSalaryConfirmedMonth'] != ym && !_salarySnoozed;

    final dueGameyas = List<Map<String, dynamic>>.from(widget.appData['gameyas'] ?? [])
        .where((g) => (g['payoutDate'] ?? '').toString().isNotEmpty && g['payoutCollected'] != true && '${g['payoutDate']}'.compareTo(now.toIso8601String().substring(0, 10)) <= 0)
        .toList();

    final rates = Map<String, dynamic>.from(widget.appData['marketRates'] ?? {});
    final prev = Map<String, dynamic>.from(widget.appData['prevMarketRates'] ?? rates);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        // Monthly Summary Ready Strip (Figma)
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: border)),
          child: Row(
            children: [
              Container(width: 7, height: 7, decoration: const BoxDecoration(color: MizanColors.emerald, shape: BoxShape.circle)),
              const SizedBox(width: 10),
              Expanded(child: Text(_ar ? 'ملخص الشهر جاهز. شوف الصورة كاملة.' : 'Your monthly summary is ready.', style: TextStyle(fontSize: 11, color: muted))),
              Icon(_ar ? Icons.chevron_left_rounded : Icons.chevron_right_rounded, size: 18, color: muted),
            ],
          ),
        ),

        // Auto-Salary Confirmation Alert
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
                Text(_ar ? 'هل نزل مرتبك (${_fmt(monthlySal)}) هذا الشهر؟' : 'Did your salary (${_fmt(monthlySal)}) arrive?', style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal, elevation: 0),
                        onPressed: () async {
                          await _addTransaction(type: 'income', amount: monthlySal, category: 'مرتب شهري', notes: 'الراتب الشهري');
                          final next = Map<String, dynamic>.from(widget.appData);
                          final ns = Map<String, dynamic>.from(next['settings'] ?? {});
                          ns['lastSalaryConfirmedMonth'] = ym;
                          next['settings'] = ns;
                          await widget.onSaveData(next);
                        },
                        child: Text(_ar ? 'نعم، نزل — أضفه' : 'Yes, add it', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: OutlinedButton(onPressed: () => setState(() => _salarySnoozed = true), child: Text(_ar ? 'لسه متأخر' : 'Not yet', style: const TextStyle(fontSize: 11)))),
                  ],
                ),
              ],
            ),
          ),

        // Gam'eya Payout Due Alert
        ...dueGameyas.map((g) {
          final totalPayout = (num.tryParse('${g['monthlyShare'] ?? 0}') ?? 0).toDouble() * (num.tryParse('${g['totalMembers'] ?? 1}') ?? 1).toDouble();
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: MizanColors.goldBg, borderRadius: BorderRadius.circular(18), border: Border.all(color: MizanColors.gold.withOpacity(0.45))),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('ميعاد قبض الجمعية!', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: MizanColors.gold)),
                const SizedBox(height: 4),
                Text('جه دورك في «${g['name']}» بمبلغ ${_fmt(totalPayout)}', style: const TextStyle(fontSize: 12, color: Colors.white)),
                const SizedBox(height: 10),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: MizanColors.gold, foregroundColor: MizanColors.charcoal, elevation: 0, minimumSize: const Size.fromHeight(38)),
                  onPressed: () async {
                    await _addTransaction(type: 'income', amount: totalPayout, category: 'مكافأة', notes: 'قبض جمعية: ${g['name']}');
                    final next = Map<String, dynamic>.from(widget.appData);
                    final list = List<Map<String, dynamic>>.from(next['gameyas'] ?? []);
                    for (final item in list) {
                      if (item['id'] == g['id']) item['payoutCollected'] = true;
                    }
                    next['gameyas'] = list;
                    await widget.onSaveData(next);
                  },
                  child: const Text('نعم، استلمت — أضفه للمحفظة', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          );
        }),

        // EXACT FIGMA HERO CARD ("المتاح للصرف بأمان")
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
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(_fmt(MizanState.safeToSpend(widget.appData), decimals: true), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: Colors.white)),
              ),
              const SizedBox(height: 4),
              Text(_ar ? 'بعد الالتزامات والادخار المحجوز' : 'After commitments & reserved savings', style: const TextStyle(fontSize: 11, color: MizanColors.mutedDark)),
              const Divider(color: Colors.white12, height: 26),
              Text(_ar ? 'ملخص الشهر' : 'Monthly summary', style: const TextStyle(fontSize: 10, color: MizanColors.mutedDark)),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _kpi(_ar ? 'إجمالي السيولة' : 'Total funds', _fmt(MizanState.totalBalance(widget.appData)), Colors.white),
                  _kpi(_ar ? 'مصاريف الشهر' : 'Spent this month', _fmt(MizanState.monthlyExpenses(widget.appData)), Colors.white),
                  _kpi(_ar ? 'التوازن المالي' : 'Balance score', '${MizanState.balanceScore(widget.appData)} / 100', MizanColors.emerald),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // EXACT FIGMA 4 QUICK ACTION BUTTONS (إضافة | مسح AI | المحافظ | المحاكي)
        Row(
          children: [
            _quickAction(Icons.add_circle_outline_rounded, _ar ? 'إضافة' : 'Add', MizanColors.emerald, surface, border, _openAddSheet),
            const SizedBox(width: 8),
            _quickAction(Icons.document_scanner_outlined, _ar ? 'مسح AI' : 'AI scan', MizanColors.royalBlue, surface, border, _scanReceiptQuick),
            const SizedBox(width: 8),
            _quickAction(Icons.account_balance_wallet_outlined, _ar ? 'المحافظ' : 'Wallets', const Color(0xFF38BDF8), surface, border, () => Navigator.push(context, MaterialPageRoute(builder: (_) => WalletsScreen(data: widget.appData, onSave: widget.onSaveData)))),
            const SizedBox(width: 8),
            _quickAction(Icons.calculate_outlined, _ar ? 'المحاكي' : 'Simulator', MizanColors.gold, surface, border, () => Navigator.push(context, MaterialPageRoute(builder: (_) => SimulatorScreen(data: widget.appData)))),
          ],
        ),
        const SizedBox(height: 20),

        // Market Pulse Header ("نبض السوق" + "أصولي ←")
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(_ar ? 'نبض السوق' : 'Market pulse', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            GestureDetector(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => WalletsScreen(data: widget.appData, onSave: widget.onSaveData))),
              child: Text(_ar ? 'أصولي ←' : 'My assets →', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: MizanColors.emerald)),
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
        const SizedBox(height: 18),

        // EXACT FIGMA CALM NEXT STEP CARD ("خطوة أهدى النهارده")
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: border)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.spa_outlined, size: 16, color: MizanColors.emerald),
                  const SizedBox(width: 6),
                  Text(_ar ? 'خطوة أهدى النهارده' : 'A calmer next step', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: MizanColors.emerald)),
                ],
              ),
              const SizedBox(height: 8),
              Text(_ar ? 'مساحة صغيرة، فرق واضح' : 'Small room. Real clarity.', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(
                _ar ? 'سجّل مصاريفك أول بأول، وخلي ميزان يحسبلك المتاح للصرف بأمان بدون توتر.' : 'Log your spending as you go and let Mizan keep your safe-to-spend balance clear.',
                style: TextStyle(fontSize: 12, height: 1.5, color: muted),
              ),
            ],
          ),
        ),

        // Mizan Plus Banner for Free Users
        if (!_isPlus) ...[
          const SizedBox(height: 16),
          GestureDetector(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PlusScreen())),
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
                        Text(_ar ? 'مساحة أكبر لفهم فلوسك.' : 'More room to understand your money.', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white)),
                        const SizedBox(height: 2),
                        Text(_ar ? 'مستشارك الذكي، مسح الفواتير، وبدون إعلانات.' : 'AI advisor, receipt scan, and ad-free.', style: const TextStyle(fontSize: 11, color: Colors.white70)),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(color: MizanColors.gold, borderRadius: BorderRadius.circular(12)),
                    child: Text(_ar ? 'اكتشف Plus' : 'Explore', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: MizanColors.charcoal)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _quickAction(IconData icon, String label, Color accent, Color surface, Color border, VoidCallback onTap) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: border)),
          child: Column(
            children: [
              Icon(icon, size: 20, color: accent),
              const SizedBox(height: 6),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _kpi(String t, String v, Color valColor) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(t, style: const TextStyle(fontSize: 10, color: MizanColors.mutedDark)),
      const SizedBox(height: 3),
      Directionality(textDirection: TextDirection.ltr, child: Text(v, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: valColor))),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: isGold ? MizanColors.gold : MizanColors.mutedDark)),
              Icon(icon, size: 17, color: accent),
            ],
          ),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text('${val.toStringAsFixed(val > 100 ? 0 : 2)} EGP', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: isGold ? MizanColors.gold : null)),
          ),
          Text(diff > 0.01 ? '▲ مرتفع' : diff < -0.01 ? '▼ منخفض' : (_ar ? 'سعر مباشر' : 'Live rate'), style: TextStyle(fontSize: 10, color: diff > 0.01 ? MizanColors.emerald : diff < -0.01 ? MizanColors.danger : MizanColors.mutedDark)),
        ],
      ),
    );
  }

  // ==================== TAB 1: EXACT FIGMA ACTIVITY ====================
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
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: _ar ? 'ابحث في معاملاتك...' : 'Search transactions...',
            prefixIcon: const Icon(Icons.search_rounded, size: 19),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _filterChip('all', _ar ? 'الكل' : 'All'),
            const SizedBox(width: 8),
            _filterChip('expense', _ar ? 'مصروف' : 'Expense'),
            const SizedBox(width: 8),
            _filterChip('income', _ar ? 'دخل' : 'Income'),
          ],
        ),
        const SizedBox(height: 14),
        if (txs.isEmpty)
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: border)),
            child: Column(
              children: [
                Icon(Icons.receipt_long_outlined, size: 32, color: muted),
                const SizedBox(height: 8),
                Text(_ar ? 'لا توجد معاملات مسجلة بعد.' : 'No transactions yet.', style: TextStyle(fontSize: 13, color: muted)),
              ],
            ),
          ),
        ...txs.map((t) {
          final isInc = t['type'] == 'income';
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: border)),
            child: Row(
              children: [
                CategoryIconBadge(category: '${t['category'] ?? ''}', isIncome: isInc),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${t['notes'] ?? t['category']}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text('${t['date']} · ${t['walletName'] ?? 'كاش'}', style: TextStyle(fontSize: 11, color: muted)),
                    ],
                  ),
                ),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    '${isInc ? '+' : '−'} ${(num.tryParse('${t['amount'] ?? 0}') ?? 0).toStringAsFixed(2)} $_cur',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: isInc ? MizanColors.emerald : null),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _filterChip(String key, String label) {
    final active = _txFilter == key;
    return ChoiceChip(
      label: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: active ? MizanColors.emerald : null)),
      selected: active,
      selectedColor: MizanColors.emeraldSoft,
      onSelected: (_) => setState(() => _txFilter = key),
    );
  }

  // ==================== TAB 2: EXACT FIGMA AI ADVISOR ====================
  Widget _buildAdvisorTab(Color surface, Color border, Color muted) {
    final quickQs = _ar
        ? ['أقدر أصرف كام النهارده؟', 'إيه أكتر حاجة بصرف عليها؟', 'إزاي أوفر 20% من دخلي؟']
        : ['How much can I spend today?', 'Where does most of my money go?', 'How can I save 20%?'];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_ar ? 'نفهمها سوا.' : 'Your money, explained.', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
          Text(_ar ? 'اسأل عن مصروفك وخططك، بكلام بسيط.' : 'Ask about your spending and goals in plain words.', style: TextStyle(fontSize: 12, color: muted)),
          const SizedBox(height: 12),
          if (_chatMsgs.isEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: quickQs.map((q) => ActionChip(
                label: Text(q, style: const TextStyle(fontSize: 11)),
                backgroundColor: surface,
                side: BorderSide(color: border),
                onPressed: () {
                  _chatCtrl.text = q;
                  _sendChat();
                },
              )).toList(),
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
                      color: isUser ? MizanColors.emeraldSoft : surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: isUser ? MizanColors.emerald.withOpacity(0.4) : border),
                    ),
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
    final reply = await MizanBackend.askAiAdvisor(
      prompt: q,
      lang: _ar ? 'ar' : 'en',
      contextData: {'balance': MizanState.totalBalance(widget.appData), 'expenses': MizanState.monthlyExpenses(widget.appData), 'safeToSpend': MizanState.safeToSpend(widget.appData)},
    );
    if (mounted) setState(() { _chatMsgs.add({'role': 'ai', 'text': reply}); _chatBusy = false; });
  }

  // ==================== TAB 3: EXACT FIGMA 2-COLUMN HUB ====================
  Widget _buildHubTab(Color surface, Color border, Color muted) {
    final country = (widget.profile?['country'] ?? 'مصر').toString();
    final cards = [
      (_ar ? 'المحافظ والتحويل' : 'Wallets', _ar ? 'شعارات البنوك والسيولة' : 'Banks & cash', Icons.account_balance_wallet_rounded, MizanColors.emerald, () => Navigator.push(context, MaterialPageRoute(builder: (_) => WalletsScreen(data: widget.appData, onSave: widget.onSaveData)))),
      (_ar ? 'الاشتراكات والأقساط' : 'Subscriptions', _ar ? 'أسعار حسب بلدك' : 'Regional prices', Icons.subscriptions_rounded, MizanColors.royalBlue, () => Navigator.push(context, MaterialPageRoute(builder: (_) => ObligationsScreen(data: widget.appData, country: country, onSave: widget.onSaveData)))),
      (_ar ? 'الجمعيات' : 'Gam\'eya', _ar ? 'تذكير موعد قبض دورك' : 'Payout reminders', Icons.groups_rounded, const Color(0xFF38BDF8), () => Navigator.push(context, MaterialPageRoute(builder: (_) => GameyaScreen(data: widget.appData, onSave: widget.onSaveData)))),
      (_ar ? 'المحاكي المالي' : 'Simulator', _ar ? 'قبل ما تشتري' : 'Before you buy', Icons.calculate_rounded, const Color(0xFFA78BFA), () => Navigator.push(context, MaterialPageRoute(builder: (_) => SimulatorScreen(data: widget.appData)))),
      (_ar ? 'حاسبة الزكاة' : 'Zakat', _ar ? 'حساب تلقائي 2.5%' : 'Auto 2.5% calc', Icons.volunteer_activism_rounded, MizanColors.gold, () => Navigator.push(context, MaterialPageRoute(builder: (_) => ZakatScreen(data: widget.appData)))),
      (_ar ? 'باقة Plus' : 'Mizan Plus', _ar ? 'بدون إعلانات + AI' : 'Ad-free + AI', Icons.workspace_premium_rounded, MizanColors.gold, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PlusScreen()))),
      (_ar ? 'الإعدادات والأمان' : 'Settings', _ar ? 'المرتب التلقائي والبصمة' : 'Salary & biometrics', Icons.settings_rounded, MizanColors.mutedDark, () => Navigator.push(context, MaterialPageRoute(builder: (_) => SettingsScreen(data: widget.appData, onSave: widget.onSaveData, onSignedOut: widget.onSignedOut)))),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      children: [
        Text(_ar ? 'كل حاجة في مكانها.' : 'Everything in balance.', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
        const SizedBox(height: 14),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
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
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      width: 38, height: 38,
                      decoration: BoxDecoration(color: c.$4.withOpacity(0.14), borderRadius: BorderRadius.circular(12)),
                      child: Icon(c.$3, color: c.$4, size: 20),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.$1, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text(c.$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10.5, color: muted)),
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
