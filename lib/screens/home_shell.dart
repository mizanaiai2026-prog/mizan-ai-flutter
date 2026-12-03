import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:image_picker/image_picker.dart';
import '../core/models/mizan_state.dart';
import '../core/services/admob_service.dart';
import '../core/services/mizan_backend.dart';
import '../core/theme/mizan_theme.dart';
import 'sub_screens.dart';

class HomeShell extends StatefulWidget {
  final bool isDark;
  final VoidCallback onToggleTheme;
  final Map<String, dynamic> globalSettings;
  final Map<String, dynamic>? profile;
  final Map<String, dynamic> appData;
  final Future<void> Function(Map<String, dynamic>) onSaveData;
  final VoidCallback onSignedOut;

  const HomeShell({
    super.key,
    required this.isDark,
    required this.onToggleTheme,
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
  BannerAd? _bannerAd;
  bool _bannerLoaded = false;

  final _chatCtrl = TextEditingController();
  final List<Map<String, String>> _chatMsgs = [];
  bool _chatBusy = false;

  bool get _isPlus => (widget.profile?['plan'] ?? 'free') == 'plus';
  String get _cur => (widget.appData['settings']?['baseCurrency'] ?? 'EGP').toString();

  @override
  void initState() {
    super.initState();
    _setupAds();
    _refreshRates();
  }

  void _setupAds() {
    final adsGlobal = widget.globalSettings['ads_enabled_global'] != false;
    final bannerOn = widget.globalSettings['ads_banner_enabled'] != false;
    final interOn = widget.globalSettings['ads_interstitial_enabled'] != false;
    final intervalMin = (widget.globalSettings['ads_interstitial_interval_min'] as num?)?.toInt() ?? 5;

    if (!_isPlus && adsGlobal && bannerOn) {
      _bannerAd = AdMobService.createBanner(
        adUnitId: (widget.globalSettings['admob_banner_id'] ?? '').toString(),
        onLoaded: () {
          if (mounted) setState(() => _bannerLoaded = true);
        },
      );
    }
    AdMobService.startTimedInterstitial(
      enabled: adsGlobal && interOn,
      isPlus: _isPlus,
      intervalMinutes: intervalMin,
      adUnitId: (widget.globalSettings['admob_interstitial_id'] ?? '').toString(),
    );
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

  String _fmt(num v) => _hideBalances ? '•••••' : '${v.toStringAsFixed(0)} $_cur';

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
      'category': category,
      'date': DateTime.now().toIso8601String().substring(0, 10),
      'notes': notes,
    });
    next['wallets'] = wallets;
    next['transactions'] = txs;
    await widget.onSaveData(next);
  }

  void _openAddSheet() {
    final amtCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    String type = 'expense';
    String cat = 'أكل وشرب';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: widget.isDark ? MizanColors.darkSurface : Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('إضافة معاملة', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    ChoiceChip(label: const Text('مصروف'), selected: type == 'expense', onSelected: (_) => setS(() => type = 'expense')),
                    const SizedBox(width: 8),
                    ChoiceChip(label: const Text('دخل'), selected: type == 'income', onSelected: (_) => setS(() => type = 'income')),
                    const Spacer(),
                    IconButton(
                      tooltip: 'مسح فاتورة بالذكاء الاصطناعي',
                      icon: const Icon(Icons.camera_alt_outlined, color: MizanColors.emerald),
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
                TextField(controller: amtCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'المبلغ')),
                const SizedBox(height: 10),
                TextField(controller: noteCtrl, decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'ملاحظة (مثال: غدا، قهوة)')),
                const SizedBox(height: 14),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal, minimumSize: const Size.fromHeight(48)),
                  onPressed: () async {
                    final amt = double.tryParse(amtCtrl.text) ?? 0;
                    if (amt <= 0) return;
                    await _addTransaction(type: type, amount: amt, category: cat, notes: noteCtrl.text.trim().isEmpty ? cat : noteCtrl.text.trim());
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: Text(type == 'income' ? 'تسجيل الدخل' : 'تسجيل المصروف', style: const TextStyle(fontWeight: FontWeight.w700)),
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
    final fullName = (widget.profile?['full_name'] ?? 'عمر').toString().split(' ').first;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              // Top App Bar
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SettingsScreen(data: widget.appData, onSave: widget.onSaveData, onSignedOut: widget.onSignedOut))),
                      child: Row(
                        children: [
                          CircleAvatar(radius: 21, backgroundColor: const Color(0xFF133A2E), child: Text(fullName.substring(0, 1), style: const TextStyle(color: MizanColors.emerald, fontWeight: FontWeight.w700))),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('صباح الخير', style: TextStyle(fontSize: 11, color: muted)),
                              Row(
                                children: [
                                  Text(fullName, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(color: _isPlus ? const Color(0xFF2A2618) : Colors.grey.withOpacity(0.2), borderRadius: BorderRadius.circular(6)),
                                    child: Text(_isPlus ? 'PLUS' : 'FREE', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: _isPlus ? MizanColors.gold : muted)),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(24), border: Border.all(color: border)),
                      child: Row(
                        children: [
                          IconButton(visualDensity: VisualDensity.compact, icon: Icon(_hideBalances ? Icons.visibility_off : Icons.visibility, size: 18), onPressed: () => setState(() => _hideBalances = !_hideBalances)),
                          IconButton(visualDensity: VisualDensity.compact, icon: Icon(isDark ? Icons.wb_sunny_outlined : Icons.nightlight_round, size: 18, color: isDark ? MizanColors.gold : null), onPressed: widget.onToggleTheme),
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
        floatingActionButton: FloatingActionButton(
          onPressed: _openAddSheet,
          backgroundColor: MizanColors.royalBlue,
          foregroundColor: Colors.white,
          shape: const CircleBorder(),
          child: const Icon(Icons.add, size: 28),
        ),
        floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
        bottomNavigationBar: BottomAppBar(
          color: isDark ? MizanColors.charcoal : Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: const CircularNotchedRectangle(),
          notchMargin: 8,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _navBtn(0, Icons.home_outlined, 'الرئيسية'),
              _navBtn(1, Icons.list_alt_rounded, 'المعاملات'),
              const SizedBox(width: 40),
              _navBtn(2, Icons.chat_bubble_outline, 'الذكي AI'),
              _navBtn(3, Icons.grid_view_rounded, 'المزيد'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navBtn(int idx, IconData icon, String label) {
    final active = _tabIndex == idx;
    return InkWell(
      onTap: () => setState(() => _tabIndex = idx),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22, color: active ? MizanColors.emerald : MizanColors.mutedDark),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 10, color: active ? MizanColors.emerald : MizanColors.mutedDark)),
          ],
        ),
      ),
    );
  }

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
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        if (salaryDue)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: MizanColors.emerald.withOpacity(0.12), borderRadius: BorderRadius.circular(18), border: Border.all(color: MizanColors.emerald.withOpacity(0.4))),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('تأكيد نزول المرتب الشهري', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: MizanColors.emerald)),
                const SizedBox(height: 4),
                Text('هل نزل مرتبك (${_fmt(monthlySal)}) هذا الشهر؟', style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal),
                        onPressed: () async {
                          await _addTransaction(type: 'income', amount: monthlySal, category: 'مرتب شهري', notes: 'الراتب الشهري');
                          final next = Map<String, dynamic>.from(widget.appData);
                          final ns = Map<String, dynamic>.from(next['settings'] ?? {});
                          ns['lastSalaryConfirmedMonth'] = ym;
                          next['settings'] = ns;
                          await widget.onSaveData(next);
                        },
                        child: const Text('نعم، نزل — أضفه', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(onPressed: () => setState(() => _salarySnoozed = true), child: const Text('لسه متأخر', style: TextStyle(fontSize: 11))),
                    ),
                  ],
                ),
              ],
            ),
          ),

        ...dueGameyas.map((g) {
          final totalPayout = (num.tryParse('${g['monthlyShare'] ?? 0}') ?? 0).toDouble() * (num.tryParse('${g['totalMembers'] ?? 1}') ?? 1).toDouble();
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: MizanColors.gold.withOpacity(0.12), borderRadius: BorderRadius.circular(18), border: Border.all(color: MizanColors.gold.withOpacity(0.4))),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('ميعاد قبض الجمعية!', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: MizanColors.gold)),
                const SizedBox(height: 4),
                Text('جه دورك في «${g['name']}» بمبلغ ${_fmt(totalPayout)}', style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 10),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: MizanColors.gold, foregroundColor: MizanColors.charcoal, minimumSize: const Size.fromHeight(38)),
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

        // Hero Safe-to-Spend Card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: MizanColors.heroNavy, borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.white.withOpacity(0.08))),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('المتاح للصرف بأمان', style: TextStyle(fontSize: 12, color: MizanColors.mutedDark)),
              const SizedBox(height: 6),
              Text(_fmt(MizanState.safeToSpend(widget.appData)), style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700, color: Colors.white)),
              const SizedBox(height: 4),
              const Text('بعد الالتزامات والادخار المحجوز', style: TextStyle(fontSize: 11, color: MizanColors.mutedDark)),
              const Divider(color: Colors.white12, height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _kpi('إجمالي السيولة', _fmt(MizanState.totalBalance(widget.appData))),
                  _kpi('مصاريف الشهر', _fmt(MizanState.monthlyExpenses(widget.appData))),
                  _kpi('التوازن المالي', '78 / 100'),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Market Pulse with Gold Color + Dollar/Euro Icons + Auto Red/Green Trend
        const Text('نبض السوق', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        GridView.count(
          shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 1.55,
          children: [
            _marketTile('ذهب 21 / جم', (rates['gold21Egp'] ?? 4650).toDouble(), (prev['gold21Egp'] ?? 4650).toDouble(), Icons.layers, MizanColors.gold, isGold: true, surface: surface, border: border),
            _marketTile('ذهب 24 / جم', (rates['gold24Egp'] ?? 5314).toDouble(), (prev['gold24Egp'] ?? 5314).toDouble(), Icons.layers, MizanColors.gold, isGold: true, surface: surface, border: border),
            _marketTile('الدولار', (rates['usdEgp'] ?? 50.8).toDouble(), (prev['usdEgp'] ?? 50.8).toDouble(), Icons.attach_money, MizanColors.emerald, surface: surface, border: border),
            _marketTile('اليورو', (rates['eurEgp'] ?? 53.6).toDouble(), (prev['eurEgp'] ?? 53.6).toDouble(), Icons.euro, MizanColors.royalBlue, surface: surface, border: border),
          ],
        ),
      ],
    );
  }

  Widget _kpi(String t, String v) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(t, style: const TextStyle(fontSize: 10, color: MizanColors.mutedDark)),
      const SizedBox(height: 2),
      Text(v, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white)),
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
              Text(title, style: TextStyle(fontSize: 11, color: isGold ? MizanColors.gold : MizanColors.mutedDark)),
              Icon(icon, size: 18, color: accent),
            ],
          ),
          Text('${val.toStringAsFixed(val > 100 ? 0 : 2)} EGP', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: isGold ? MizanColors.gold : null)),
          Text(diff > 0.01 ? '▲ مرتفع' : diff < -0.01 ? '▼ منخفض' : 'سعر مباشر', style: TextStyle(fontSize: 10, color: diff > 0.01 ? MizanColors.emerald : diff < -0.01 ? MizanColors.danger : MizanColors.mutedDark)),
        ],
      ),
    );
  }

  Widget _buildActivityTab(Color surface, Color border, Color muted) {
    final txs = List<Map<String, dynamic>>.from(widget.appData['transactions'] ?? []);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('كل حركة، واضحة.', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        const SizedBox(height: 14),
        if (txs.isEmpty) Center(child: Padding(padding: const EdgeInsets.all(32), child: Text('لا توجد معاملات مسجلة بعد.', style: TextStyle(color: muted)))),
        ...txs.map((t) => Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            title: Text('${t['notes'] ?? t['category']}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            subtitle: Text('${t['date']}', style: TextStyle(fontSize: 11, color: muted)),
            trailing: Text('${t['type'] == 'income' ? '+' : '-'}${t['amount']} $_cur', style: TextStyle(fontWeight: FontWeight.w700, color: t['type'] == 'income' ? MizanColors.emerald : null)),
          ),
        )),
      ],
    );
  }

  Widget _buildAdvisorTab(Color surface, Color border, Color muted) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('نفهمها سوا.', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          Text('اسأل عن مصروفك وخططك، بكلام بسيط.', style: TextStyle(fontSize: 12, color: muted)),
          const SizedBox(height: 12),
          Expanded(
            child: ListView.builder(
              itemCount: _chatMsgs.length,
              itemBuilder: (_, i) {
                final m = _chatMsgs[i];
                final isUser = m['role'] == 'user';
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: isUser ? const Color(0xFF133A2E) : surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: border)),
                  child: Text(m['text'] ?? '', style: TextStyle(fontSize: 12, color: isUser ? Colors.white : null)),
                );
              },
            ),
          ),
          Row(
            children: [
              Expanded(child: TextField(controller: _chatCtrl, decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'اكتب سؤالك هنا...'))),
              const SizedBox(width: 8),
              IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal),
                icon: _chatBusy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send),
                onPressed: _chatBusy ? null : () async {
                  final q = _chatCtrl.text.trim();
                  if (q.isEmpty) return;
                  _chatCtrl.clear();
                  setState(() { _chatMsgs.add({'role': 'user', 'text': q}); _chatBusy = true; });
                  final reply = await MizanBackend.askAiAdvisor(prompt: q, contextData: {'balance': MizanState.totalBalance(widget.appData), 'expenses': MizanState.monthlyExpenses(widget.appData)});
                  if (mounted) setState(() { _chatMsgs.add({'role': 'ai', 'text': reply}); _chatBusy = false; });
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHubTab(Color surface, Color border, Color muted) {
    final country = (widget.profile?['country'] ?? 'مصر').toString();
    final items = [
      ('المحافظ والتحويل', 'شعارات البنوك والتحويل الداخلي', Icons.account_balance_wallet_outlined, () => Navigator.push(context, MaterialPageRoute(builder: (_) => WalletsScreen(data: widget.appData, onSave: widget.onSaveData)))),
      ('الأقساط والاشتراكات', 'أسعار محدّثة حسب بلدك', Icons.calendar_month_outlined, () => Navigator.push(context, MaterialPageRoute(builder: (_) => ObligationsScreen(data: widget.appData, country: country, onSave: widget.onSaveData)))),
      ('الجمعيات والتحديات', 'تذكير تلقائي بموعد قبض دورك', Icons.groups_outlined, () => Navigator.push(context, MaterialPageRoute(builder: (_) => GameyaScreen(data: widget.appData, onSave: widget.onSaveData)))),
      ('إعدادات الحساب والأمان', 'المرتب التلقائي والبصمة والـ PIN', Icons.settings_outlined, () => Navigator.push(context, MaterialPageRoute(builder: (_) => SettingsScreen(data: widget.appData, onSave: widget.onSaveData, onSignedOut: widget.onSignedOut)))),
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('كل حاجة في مكانها.', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        const SizedBox(height: 14),
        ...items.map((it) => Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: Container(width: 40, height: 40, decoration: BoxDecoration(color: MizanColors.emerald.withOpacity(0.12), borderRadius: BorderRadius.circular(12)), child: Icon(it.$3, color: MizanColors.emerald)),
            title: Text(it.$1, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            subtitle: Text(it.$2, style: TextStyle(fontSize: 11, color: muted)),
            trailing: const Icon(Icons.chevron_left),
            onTap: it.$4,
          ),
        )),
      ],
    );
  }
}
