import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/models/mizan_state.dart';
import '../core/services/biometric_service.dart';
import '../core/services/export_service.dart';
import '../core/services/mizan_backend.dart';
import '../core/services/notification_service.dart';
import '../core/theme/mizan_theme.dart';
import '../widgets/mizan_badges.dart';

class SettingsScreen extends StatefulWidget {
  final Map<String, dynamic> data;
  final Map<String, dynamic>? profile;
  final bool isPlus;
  final Future<void> Function(Map<String, dynamic>, {Map<String, dynamic>? profilePatch}) onSave;
  final VoidCallback onRequirePlus;
  final VoidCallback onSignedOut;

  const SettingsScreen({
    super.key,
    required this.data,
    required this.profile,
    required this.isPlus,
    required this.onSave,
    required this.onRequirePlus,
    required this.onSignedOut,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  late TextEditingController _nameCtrl;
  late TextEditingController _ageCtrl;
  late TextEditingController _incomeCtrl;
  late TextEditingController _savingsCtrl;
  late TextEditingController _workHoursCtrl;
  late TextEditingController _paydayCtrl;
  late TextEditingController _pinCtrl;
  final _deleteConfirmCtrl = TextEditingController();

  late String _country;
  late String _gender;
  late String _currency;
  late String _salaryWalletId;
  late bool _autoSalary;
  late bool _lockEnabled;
  late bool _shakeToHide;
  late bool _dailyNotif;
  late int _dailyHour;
  late bool _billsNotif;
  late bool _budgetNotif;
  bool _hasPendingSync = false;

  static const _countries = ['مصر', 'السعودية', 'الإمارات', 'الكويت', 'قطر', 'الأردن', 'أخرى'];
  static const _currencies = ['EGP', 'SAR', 'AED', 'USD', 'KWD', 'QAR', 'EUR'];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 6, vsync: this);
    final s = Map<String, dynamic>.from(widget.data['settings'] ?? {});
    final wallets = List<Map<String, dynamic>>.from(widget.data['wallets'] ?? []);

    _nameCtrl = TextEditingController(text: '${widget.profile?['full_name'] ?? ''}');
    _ageCtrl = TextEditingController(text: '${widget.profile?['age'] ?? ''}');
    _country = _countries.contains('${widget.profile?['country']}') ? '${widget.profile?['country']}' : 'مصر';
    _gender = ['male', 'female'].contains('${widget.profile?['gender']}') ? '${widget.profile?['gender']}' : 'male';
    _currency = _currencies.contains('${s['baseCurrency']}') ? '${s['baseCurrency']}' : 'EGP';
    _incomeCtrl = TextEditingController(text: '${s['monthlyIncome'] ?? 0}');
    _savingsCtrl = TextEditingController(text: '${s['monthlySavingsGoal'] ?? 0}');
    _workHoursCtrl = TextEditingController(text: '${s['monthlyWorkHours'] ?? 160}');
    _paydayCtrl = TextEditingController(text: '${s['salaryPayday'] ?? 25}');
    _pinCtrl = TextEditingController(text: '${s['appPin'] ?? ''}');

    final defaultWId = wallets.isNotEmpty ? '${wallets.first['id']}' : 'w_cash';
    final savedWId = '${s['salaryWalletId'] ?? defaultWId}';
    _salaryWalletId = wallets.any((w) => '${w['id']}' == savedWId) ? savedWId : defaultWId;

    _autoSalary = s['autoSalaryEnabled'] == true;
    _lockEnabled = s['appLockEnabled'] == true;
    _shakeToHide = s['shakeToHideEnabled'] != false;
    _dailyNotif = s['notifDailyReminder'] != false;
    _dailyHour = (num.tryParse('${s['notifDailyHour'] ?? 21}') ?? 21).toInt();
    _billsNotif = s['notifBillsReminder'] != false;
    _budgetNotif = s['notifBudgetAlerts'] != false;
    _checkSync();
  }

  Future<void> _checkSync() async {
    final pending = await MizanBackend.hasPendingOfflineSync();
    if (mounted) setState(() => _hasPendingSync = pending);
  }

  Future<void> _saveSettings() async {
    final next = Map<String, dynamic>.from(widget.data);
    final s = Map<String, dynamic>.from(next['settings'] ?? {});
    s['baseCurrency'] = _currency;
    s['monthlyIncome'] = double.tryParse(_incomeCtrl.text) ?? 0.0;
    s['monthlySavingsGoal'] = double.tryParse(_savingsCtrl.text) ?? 0.0;
    s['monthlyWorkHours'] = (int.tryParse(_workHoursCtrl.text) ?? 160).clamp(1, 500);
    s['salaryPayday'] = (int.tryParse(_paydayCtrl.text) ?? 25).clamp(1, 31);
    s['salaryWalletId'] = _salaryWalletId;
    s['autoSalaryEnabled'] = _autoSalary;
    s['appLockEnabled'] = _lockEnabled;
    s['appPin'] = _pinCtrl.text.trim();
    s['shakeToHideEnabled'] = _shakeToHide;
    s['notifDailyReminder'] = _dailyNotif;
    s['notifDailyHour'] = _dailyHour;
    s['notifBillsReminder'] = _billsNotif;
    s['notifBudgetAlerts'] = _budgetNotif;
    next['settings'] = s;

    final profilePatch = <String, dynamic>{
      'full_name': _nameCtrl.text.trim(),
      'country': _country,
      'gender': _gender,
      if (int.tryParse(_ageCtrl.text.trim()) != null) 'age': int.parse(_ageCtrl.text.trim()),
    };

    await widget.onSave(next, profilePatch: profilePatch);
    await NotificationService.scheduleDailyReminder(enabled: _dailyNotif, hour: _dailyHour);
    await _checkSync();
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ جميع الإعدادات بنجاح ✓')));
  }

  @override
  Widget build(BuildContext context) {
    final wallets = List<Map<String, dynamic>>.from(widget.data['wallets'] ?? []);
    final firstChar = _nameCtrl.text.trim().isNotEmpty ? _nameCtrl.text.trim().substring(0, 1) : 'ع';

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('إعدادات الحساب والأمان', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          centerTitle: true,
          backgroundColor: Colors.transparent,
          elevation: 0,
          bottom: TabBar(
            controller: _tabCtrl,
            isScrollable: true,
            indicatorColor: MizanColors.emerald,
            labelColor: MizanColors.emerald,
            unselectedLabelColor: MizanColors.mutedDark,
            tabs: const [
              Tab(text: 'حسابي'),
              Tab(text: 'الأمان'),
              Tab(text: 'الإشعارات'),
              Tab(text: 'الخصوصية والبيانات'),
              Tab(text: 'الاشتراك'),
              Tab(text: 'منطقة الخطر'),
            ],
          ),
        ),
        body: TabBarView(
          controller: _tabCtrl,
          children: [
            // TAB 1: ACCOUNT (EXACT WEB v23 PARITY)
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                mizanCard(
                  context,
                  child: Row(
                    children: [
                      CircleAvatar(radius: 24, backgroundColor: MizanColors.emeraldSoft, child: Text(firstChar, style: const TextStyle(color: MizanColors.emerald, fontWeight: FontWeight.w700, fontSize: 18))),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_nameCtrl.text.trim().isEmpty ? 'مستخدم ميزان' : _nameCtrl.text.trim(), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                            GestureDetector(
                              onTap: () async {
                                if (!widget.isPlus) { widget.onRequirePlus(); return; }
                                await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 70);
                                if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم اختيار الصورة الشخصية ✓')));
                              },
                              child: Text(widget.isPlus ? 'تغيير الصورة الشخصية' : 'تغيير الصورة · PLUS', style: const TextStyle(fontSize: 11, color: MizanColors.emerald, fontWeight: FontWeight.w600)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                mizanCard(
                  context,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('البيانات الشخصية والعملة', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 12),
                      TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'الاسم الكامل')),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _country,
                              items: _countries.map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 13)))).toList(),
                              onChanged: (v) => setState(() => _country = v ?? 'مصر'),
                              decoration: const InputDecoration(labelText: 'البلد'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _currency,
                              items: _currencies.map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 13)))).toList(),
                              onChanged: (v) => setState(() => _currency = v ?? 'EGP'),
                              decoration: const InputDecoration(labelText: 'العملة الأساسية'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: TextField(controller: _ageCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'العمر'))),
                          const SizedBox(width: 8),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _gender,
                              items: const [DropdownMenuItem(value: 'male', child: Text('ذكر')), DropdownMenuItem(value: 'female', child: Text('أنثى'))],
                              onChanged: (v) => setState(() => _gender = v ?? 'male'),
                              decoration: const InputDecoration(labelText: 'النوع'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                mizanCard(
                  context,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('الدخل والمرتب الشهري التلقائي', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 12),
                      TextField(controller: _incomeCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'الدخل / المرتب الشهري ($_currency)')),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: TextField(controller: _savingsCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'الادخار المحجوز ($_currency)'))),
                          const SizedBox(width: 8),
                          Expanded(child: TextField(controller: _workHoursCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'ساعات العمل/شهر'))),
                        ],
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('تذكير نزول المرتب التلقائي', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        subtitle: const Text('يظهر إشعار تأكيد يوم القبض قبل إضافته لمحفظتك', style: TextStyle(fontSize: 11, color: MizanColors.mutedDark)),
                        activeColor: MizanColors.emerald,
                        value: _autoSalary,
                        onChanged: (v) => setState(() => _autoSalary = v),
                      ),
                      if (_autoSalary) ...[
                        TextField(controller: _paydayCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'يوم القبض كل شهر (1 - 31)')),
                        if (wallets.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          DropdownButtonFormField<String>(
                            value: _salaryWalletId,
                            items: wallets.map((w) => DropdownMenuItem(value: '${w['id']}', child: Text('${w['name']}', style: const TextStyle(fontSize: 13)))).toList(),
                            onChanged: (v) => setState(() => _salaryWalletId = v ?? _salaryWalletId),
                            decoration: const InputDecoration(labelText: 'محفظة استلام المرتب'),
                          ),
                        ],
                      ],
                      const SizedBox(height: 14),
                      ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal, minimumSize: const Size.fromHeight(48)), onPressed: _saveSettings, child: const Text('حفظ التعديلات', style: TextStyle(fontWeight: FontWeight.w700))),
                    ],
                  ),
                ),
              ],
            ),

            // TAB 2: SECURITY (Biometrics + PIN + Shake to Hide)
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                mizanCard(
                  context,
                  child: const Row(children: [Icon(Icons.verified_user_outlined, color: MizanColors.emerald), SizedBox(width: 10), Text('دخول مريح، وتحكم واضح.', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700))]),
                ),
                const SizedBox(height: 12),
                mizanCard(
                  context,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('قفل التطبيق بالبصمة والـ PIN', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        activeColor: MizanColors.emerald,
                        value: _lockEnabled,
                        onChanged: (v) async {
                          if (v) {
                            final avail = await BiometricService.isAvailable();
                            if (avail) {
                              final ok = await BiometricService.authenticate(isAr: true);
                              if (!ok) return;
                            }
                          }
                          setState(() => _lockEnabled = v);
                        },
                      ),
                      TextField(controller: _pinCtrl, maxLength: 4, obscureText: true, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'رمز PIN احتياطي (4 أرقام)')),
                      const Divider(height: 20),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('إخفاء الأرصدة بهزّ الموبايل (Shake to Hide)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        subtitle: const Text('هزّة خفيفة للموبايل تُخفي الأرقام فوراً لو حد جنبك', style: TextStyle(fontSize: 11, color: MizanColors.mutedDark)),
                        activeColor: MizanColors.emerald,
                        value: _shakeToHide,
                        onChanged: (v) => setState(() => _shakeToHide = v),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal, minimumSize: const Size.fromHeight(46)), onPressed: _saveSettings, child: const Text('حفظ إعدادات الأمان', style: TextStyle(fontWeight: FontWeight.w700))),
                    ],
                  ),
                ),
              ],
            ),

            // TAB 3: NOTIFICATIONS (Offline Daily + Bills + Smart Budget Alerts)
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                mizanCard(
                  context,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('التذكير اليومي (يعمل بدون إنترنت)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        subtitle: Text('يصلك يومياً الساعة $_dailyHour:00 لتسجيل مصاريفك', style: const TextStyle(fontSize: 11, color: MizanColors.mutedDark)),
                        activeColor: MizanColors.emerald,
                        value: _dailyNotif,
                        onChanged: (v) async {
                          if (v) await NotificationService.requestPermission();
                          setState(() => _dailyNotif = v);
                        },
                      ),
                      if (_dailyNotif)
                        DropdownButtonFormField<int>(
                          value: _dailyHour,
                          items: [18, 19, 20, 21, 22, 23].map((h) => DropdownMenuItem(value: h, child: Text('الساعة $h:00 مساءً'))).toList(),
                          onChanged: (v) => setState(() => _dailyHour = v ?? 21),
                          decoration: const InputDecoration(labelText: 'موعد التذكير اليومي'),
                        ),
                      const Divider(height: 20),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('تنبيهات الميزانية الذكية (80% / 100%)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        activeColor: MizanColors.emerald,
                        value: _budgetNotif,
                        onChanged: (v) => setState(() => _budgetNotif = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('تذكير الفواتير والاشتراكات والجمعيات', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        activeColor: MizanColors.emerald,
                        value: _billsNotif,
                        onChanged: (v) => setState(() => _billsNotif = v),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal, minimumSize: const Size.fromHeight(46)), onPressed: _saveSettings, child: const Text('حفظ وجدولة الإشعارات', style: TextStyle(fontWeight: FontWeight.w700))),
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: () => NotificationService.showInstant(title: 'تجربة إشعار ميزان AI', body: 'الإشعارات المحلية شغالة بنجاح على جهازك ✓'),
                        child: const Text('إرسال إشعار تجريبي الآن'),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // TAB 4: PRIVACY, EXPORT & OFFLINE SYNC
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                mizanCard(
                  context,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('نسخة واضحة من أرقامك.', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      const Text('صدّر معاملاتك وراجعها وقت ما تحتاج بصيغة PDF أو CSV.', style: TextStyle(fontSize: 12, color: MizanColors.mutedDark)),
                      const SizedBox(height: 14),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal, minimumSize: const Size.fromHeight(46)),
                        icon: const Icon(Icons.picture_as_pdf_rounded),
                        label: Text(widget.isPlus ? 'تصدير تقرير PDF احترافي' : 'تصدير تقرير PDF (Plus فقط)', style: const TextStyle(fontWeight: FontWeight.w700)),
                        onPressed: () {
                          if (!widget.isPlus) { widget.onRequirePlus(); return; }
                          ExportService.exportProPdf(widget.data, userName: _nameCtrl.text.trim().isEmpty ? 'User' : _nameCtrl.text.trim());
                        },
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                        icon: const Icon(Icons.table_chart_outlined),
                        label: const Text('تصدير ملف CSV (Excel)', style: TextStyle(fontWeight: FontWeight.w700)),
                        onPressed: () => ExportService.exportCsv(widget.data),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                mizanCard(
                  context,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('حالة المزامنة السحابية', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                          Text(_hasPendingSync ? 'توجد تعديلات محلية بانتظار الإنترنت' : 'جميع بياناتك متزامنة بأمان ✓', style: TextStyle(fontSize: 11, color: _hasPendingSync ? MizanColors.gold : MizanColors.emerald)),
                        ],
                      ),
                      TextButton(
                        onPressed: () async {
                          final ok = await MizanBackend.flushOfflineQueue();
                          await _checkSync();
                          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ok ? 'تمت المزامنة بنجاح ✓' : 'لا يوجد اتصال بالإنترنت حالياً')));
                        },
                        child: const Text('مزامنة الآن'),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // TAB 5: SUBSCRIPTION (EXACT WEB v23 PARITY)
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                mizanCard(
                  context,
                  borderColor: widget.isPlus ? MizanColors.gold.withOpacity(0.5) : null,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerRight,
                        child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: MizanColors.goldBg, borderRadius: BorderRadius.circular(6)), child: Text(widget.isPlus ? 'PLUS' : 'FREE', style: const TextStyle(fontSize: 10, color: MizanColors.gold, fontWeight: FontWeight.w700))),
                      ),
                      const SizedBox(height: 10),
                      Text(widget.isPlus ? 'باقتك مفعّلة ✓' : 'أنت على الباقة المجانية', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                      if (widget.profile?['plan_expires_at'] != null) ...[
                        const SizedBox(height: 4),
                        Text('تاريخ الانتهاء: ${'${widget.profile!['plan_expires_at']}'.substring(0, 10)}', style: const TextStyle(fontSize: 12, color: MizanColors.mutedDark)),
                      ],
                      const SizedBox(height: 14),
                      if (!widget.isPlus)
                        ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: MizanColors.gold, foregroundColor: MizanColors.charcoal, minimumSize: const Size.fromHeight(46)), onPressed: widget.onRequirePlus, child: const Text('اكتشف باقة Plus', style: TextStyle(fontWeight: FontWeight.w700)))
                      else
                        OutlinedButton(
                          onPressed: () async {
                            final confirm = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => Directionality(
                                textDirection: TextDirection.rtl,
                                child: AlertDialog(
                                  title: const Text('تأكيد إلغاء اشتراك Plus؟'),
                                  content: const Text('ستفقد مزايا الذكاء الاصطناعي والـ PDF وتعود للباقة المجانية.'),
                                  actions: [
                                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('تراجع')),
                                    TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('نعم، إلغاء', style: TextStyle(color: MizanColors.danger))),
                                  ],
                                ),
                              ),
                            );
                            if (confirm == true) {
                              await MizanBackend.cancelSubscription();
                              if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم إلغاء اشتراك Plus')));
                            }
                          },
                          child: const Text('إلغاء اشتراك Plus', style: TextStyle(color: MizanColors.danger)),
                        ),
                    ],
                  ),
                ),
              ],
            ),

            // TAB 6: DANGER ZONE (EXACT WEB v23 PARITY + DELETE CONFIRMATION)
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                mizanCard(
                  context,
                  borderColor: MizanColors.danger.withOpacity(0.45),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(Icons.warning_amber_rounded, color: MizanColors.danger, size: 36),
                      const SizedBox(height: 8),
                      const Text('حذف الحساب أو تصفير البيانات', textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: MizanColors.danger)),
                      const SizedBox(height: 6),
                      const Text('يمكنك تصدير بياناتك أولاً قبل اتخاذ أي إجراء لا يمكن التراجع عنه.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: MizanColors.mutedDark)),
                      const SizedBox(height: 14),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.download_rounded),
                        label: const Text('تصدير بياناتي أولاً (CSV)'),
                        onPressed: () => ExportService.exportCsv(widget.data),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.restart_alt_rounded, color: MizanColors.gold),
                        label: const Text('تصفير جميع البيانات المالية', style: TextStyle(color: MizanColors.gold)),
                        onPressed: () async {
                          final fresh = MizanState.createDefault();
                          fresh['settings']['onboardingCompleted'] = true;
                          await widget.onSave(fresh);
                          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تصفير البيانات ✓')));
                        },
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.logout_rounded, color: MizanColors.danger),
                        label: const Text('تسجيل الخروج', style: TextStyle(color: MizanColors.danger)),
                        onPressed: () async {
                          await Supabase.instance.client.auth.signOut();
                          if (mounted) { Navigator.of(context).pop(); widget.onSignedOut(); }
                        },
                      ),
                      const Divider(height: 26),
                      TextField(
                        controller: _deleteConfirmCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(labelText: 'اكتب "حذف" لتفعيل زر حذف الحساب نهائياً'),
                      ),
                      const SizedBox(height: 10),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: MizanColors.danger, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(46)),
                        icon: const Icon(Icons.delete_forever_rounded),
                        label: const Text('حذف الحساب نهائياً'),
                        onPressed: (_deleteConfirmCtrl.text.trim() != 'حذف' && _deleteConfirmCtrl.text.trim().toUpperCase() != 'DELETE')
                            ? null
                            : () async {
                                final ok = await MizanBackend.deleteAccount();
                                if (ok) {
                                  await Supabase.instance.client.auth.signOut();
                                  if (mounted) { Navigator.of(context).pop(); widget.onSignedOut(); }
                                }
                              },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
