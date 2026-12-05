import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/models/mizan_state.dart';
import '../core/services/biometric_service.dart';
import '../core/services/export_service.dart';
import '../core/services/mizan_backend.dart';
import '../core/services/notification_service.dart';
import '../core/theme/mizan_theme.dart';
import '../widgets/mizan_badges.dart';

class SettingsScreen extends StatefulWidget {
  final bool isAr;
  final Map<String, dynamic> data;
  final Map<String, dynamic>? profile;
  final bool isPlus;
  final String? localAvatarPath;
  final ValueChanged<String> onAvatarChanged;
  final Future<void> Function(Map<String, dynamic>, {Map<String, dynamic>? profilePatch}) onSave;
  final VoidCallback onRequirePlus;
  final VoidCallback onSignedOut;

  const SettingsScreen({
    super.key,
    required this.isAr,
    required this.data,
    required this.profile,
    required this.isPlus,
    required this.localAvatarPath,
    required this.onAvatarChanged,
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
  String? _avatarPath;

  static const _countries = ['مصر', 'السعودية', 'الإمارات', 'الكويت', 'قطر', 'الأردن', 'أخرى'];
  static const _currencies = ['EGP', 'SAR', 'AED', 'USD', 'KWD', 'QAR', 'EUR'];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 6, vsync: this);
    final s = Map<String, dynamic>.from(widget.data['settings'] ?? {});
    final wallets = List<Map<String, dynamic>>.from(widget.data['wallets'] ?? []);

    _avatarPath = widget.localAvatarPath;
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
    _loadLocalLockAndSync();
  }

  Future<void> _loadLocalLockAndSync() async {
    final localLock = await MizanBackend.getLocalLockEnabled();
    final localPin = await MizanBackend.getLocalPin();
    final pending = await MizanBackend.hasPendingOfflineSync();
    if (mounted) {
      setState(() {
        _lockEnabled = localLock;
        if (localPin.isNotEmpty) _pinCtrl.text = localPin;
        _hasPendingSync = pending;
      });
    }
  }

  /// Pick & save avatar STRICTLY on the user's device (no server upload)
  Future<void> _pickLocalAvatar() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 75);
    if (picked == null) return;
    final docsDir = await getApplicationDocumentsDirectory();
    final localFile = File('${docsDir.path}/mizan_user_avatar_${DateTime.now().millisecondsSinceEpoch}.jpg');
    await File(picked.path).copy(localFile.path);
    await MizanBackend.setLocalAvatarPath(localFile.path);
    widget.onAvatarChanged(localFile.path);
    if (mounted) {
      setState(() => _avatarPath = localFile.path);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.isAr ? 'تم حفظ صورتك الشخصية على جهازك ✓' : 'Profile photo saved on your device ✓')),
      );
    }
  }

  Future<void> _saveSettings() async {
    await MizanBackend.setLocalLock(enabled: _lockEnabled, pin: _pinCtrl.text.trim());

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
    await NotificationService.scheduleDailyReminder(enabled: _dailyNotif, hour: _dailyHour, isAr: widget.isAr);
    final pending = await MizanBackend.hasPendingOfflineSync();
    if (mounted) {
      setState(() => _hasPendingSync = pending);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(widget.isAr ? 'تم حفظ جميع الإعدادات بنجاح ✓' : 'Settings saved successfully ✓')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = widget.isAr;
    final wallets = List<Map<String, dynamic>>.from(widget.data['wallets'] ?? []);
    final firstChar = _nameCtrl.text.trim().isNotEmpty ? _nameCtrl.text.trim().substring(0, 1) : (ar ? 'ع' : 'U');
    final hasLocalAvatar = _avatarPath != null && File(_avatarPath!).existsSync();

    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: Text(ar ? 'إعدادات الحساب والأمان' : 'Account & Security Settings', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          centerTitle: true,
          backgroundColor: Colors.transparent,
          elevation: 0,
          bottom: TabBar(
            controller: _tabCtrl,
            isScrollable: true,
            indicatorColor: MizanColors.emerald,
            labelColor: MizanColors.emerald,
            unselectedLabelColor: MizanColors.muted(context),
            tabs: [
              Tab(text: ar ? 'حسابي' : 'Account'),
              Tab(text: ar ? 'الأمان' : 'Security'),
              Tab(text: ar ? 'الإشعارات' : 'Notifications'),
              Tab(text: ar ? 'الخصوصية والبيانات' : 'Data & Export'),
              Tab(text: ar ? 'الاشتراك' : 'Subscription'),
              Tab(text: ar ? 'حذف الحساب والبيانات' : 'Delete Account & Data'),
            ],
          ),
        ),
        body: TabBarView(
          controller: _tabCtrl,
          children: [
            // TAB 1: ACCOUNT
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                mizanCard(
                  context,
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: MizanColors.emeraldSoft,
                        backgroundImage: hasLocalAvatar ? FileImage(File(_avatarPath!)) : null,
                        child: hasLocalAvatar ? null : Text(firstChar, style: const TextStyle(color: MizanColors.emerald, fontWeight: FontWeight.w700, fontSize: 18)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_nameCtrl.text.trim().isEmpty ? (ar ? 'مستخدم ميزان' : 'Mizan User') : _nameCtrl.text.trim(), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                            GestureDetector(
                              onTap: _pickLocalAvatar,
                              child: Text(ar ? 'تغيير الصورة (تُحفظ على جهازك فقط)' : 'Change photo (saved on device only)', style: const TextStyle(fontSize: 11, color: MizanColors.emerald, fontWeight: FontWeight.w600)),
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
                      Text(ar ? 'البيانات الشخصية والعملة' : 'Personal Info & Currency', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 12),
                      TextField(controller: _nameCtrl, decoration: InputDecoration(labelText: ar ? 'الاسم الكامل' : 'Full Name')),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _country,
                              items: _countries.map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 13)))).toList(),
                              onChanged: (v) => setState(() => _country = v ?? 'مصر'),
                              decoration: InputDecoration(labelText: ar ? 'البلد' : 'Country'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _currency,
                              items: _currencies.map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 13)))).toList(),
                              onChanged: (v) => setState(() => _currency = v ?? 'EGP'),
                              decoration: InputDecoration(labelText: ar ? 'العملة الأساسية' : 'Currency'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: TextField(controller: _ageCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: ar ? 'العمر' : 'Age'))),
                          const SizedBox(width: 8),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _gender,
                              items: [DropdownMenuItem(value: 'male', child: Text(ar ? 'ذكر' : 'Male')), DropdownMenuItem(value: 'female', child: Text(ar ? 'أنثى' : 'Female'))],
                              onChanged: (v) => setState(() => _gender = v ?? 'male'),
                              decoration: InputDecoration(labelText: ar ? 'النوع' : 'Gender'),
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
                      Text(ar ? 'الدخل والمرتب الشهري التلقائي' : 'Income & Auto-Salary', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 12),
                      TextField(controller: _incomeCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: ar ? 'الدخل / المرتب الشهري ($_currency)' : 'Monthly Income ($_currency)')),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: TextField(controller: _savingsCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: ar ? 'الادخار المحجوز' : 'Reserved Savings'))),
                          const SizedBox(width: 8),
                          Expanded(child: TextField(controller: _workHoursCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: ar ? 'ساعات العمل/شهر' : 'Work Hours/mo'))),
                        ],
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(ar ? 'تذكير نزول المرتب التلقائي' : 'Auto-Salary Reminder', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        activeColor: MizanColors.emerald,
                        value: _autoSalary,
                        onChanged: (v) => setState(() => _autoSalary = v),
                      ),
                      if (_autoSalary) ...[
                        TextField(controller: _paydayCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: ar ? 'يوم القبض كل شهر (1 - 31)' : 'Payday (1 - 31)')),
                        if (wallets.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          DropdownButtonFormField<String>(
                            value: _salaryWalletId,
                            items: wallets.map((w) => DropdownMenuItem(value: '${w['id']}', child: Text(MizanState.tWallet('${w['name']}', ar), style: const TextStyle(fontSize: 13)))).toList(),
                            onChanged: (v) => setState(() => _salaryWalletId = v ?? _salaryWalletId),
                            decoration: InputDecoration(labelText: ar ? 'محفظة استلام المرتب' : 'Salary Wallet'),
                          ),
                        ],
                      ],
                      const SizedBox(height: 14),
                      ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal, minimumSize: const Size.fromHeight(48)), onPressed: _saveSettings, child: Text(ar ? 'حفظ التعديلات' : 'Save Changes', style: const TextStyle(fontWeight: FontWeight.w700))),
                    ],
                  ),
                ),
              ],
            ),

            // TAB 2: SECURITY (Persistent Local Lock)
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
                        title: Text(ar ? 'قفل التطبيق بالبصمة والـ PIN' : 'Lock App with Biometrics & PIN', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        subtitle: Text(ar ? 'محفوظ محلياً على جهازك ولا يُلغى تلقائياً' : 'Saved locally on device — never resets', style: TextStyle(fontSize: 11, color: MizanColors.muted(context))),
                        activeColor: MizanColors.emerald,
                        value: _lockEnabled,
                        onChanged: (v) async {
                          if (v) {
                            final avail = await BiometricService.isAvailable();
                            if (avail) {
                              final ok = await BiometricService.authenticate(isAr: ar);
                              if (!ok) return;
                            }
                          }
                          setState(() => _lockEnabled = v);
                          await MizanBackend.setLocalLock(enabled: v, pin: _pinCtrl.text.trim());
                        },
                      ),
                      TextField(controller: _pinCtrl, maxLength: 4, obscureText: true, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: ar ? 'رمز PIN احتياطي (4 أرقام)' : 'Backup PIN (4 digits)')),
                      const Divider(height: 20),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(ar ? 'تضبيب الأرصدة بهزّ الموبايل (Shake to Blur)' : 'Shake Phone to Blur Balances', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        activeColor: MizanColors.emerald,
                        value: _shakeToHide,
                        onChanged: (v) => setState(() => _shakeToHide = v),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal, minimumSize: const Size.fromHeight(46)), onPressed: _saveSettings, child: Text(ar ? 'حفظ إعدادات الأمان' : 'Save Security Settings', style: const TextStyle(fontWeight: FontWeight.w700))),
                    ],
                  ),
                ),
              ],
            ),

            // TAB 3: NOTIFICATIONS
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
                        title: Text(ar ? 'التذكير اليومي (يعمل بدون إنترنت)' : 'Daily Offline Reminder', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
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
                          items: [18, 19, 20, 21, 22, 23].map((h) => DropdownMenuItem(value: h, child: Text(ar ? 'الساعة $h:00 مساءً' : '$h:00 PM'))).toList(),
                          onChanged: (v) => setState(() => _dailyHour = v ?? 21),
                          decoration: InputDecoration(labelText: ar ? 'موعد التذكير اليومي' : 'Reminder Hour'),
                        ),
                      const Divider(height: 20),
                      SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(ar ? 'تنبيهات الميزانية الذكية (80% / 100%)' : 'Smart Budget Alerts (80% / 100%)', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)), activeColor: MizanColors.emerald, value: _budgetNotif, onChanged: (v) => setState(() => _budgetNotif = v)),
                      SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(ar ? 'تذكير الفواتير والاشتراكات' : 'Bills & Subscriptions Reminder', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)), activeColor: MizanColors.emerald, value: _billsNotif, onChanged: (v) => setState(() => _billsNotif = v)),
                      const SizedBox(height: 12),
                      ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal, minimumSize: const Size.fromHeight(46)), onPressed: _saveSettings, child: Text(ar ? 'حفظ وجدولة الإشعارات' : 'Save & Schedule Notifications', style: const TextStyle(fontWeight: FontWeight.w700))),
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: () => NotificationService.showInstant(title: ar ? 'تجربة إشعار ميزان AI' : 'Mizan AI Test Alert', body: ar ? 'الإشعارات شغالة بنجاح على جهازك ✓' : 'Local notifications are working ✓'),
                        child: Text(ar ? 'إرسال إشعار تجريبي الآن' : 'Send Test Notification Now'),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // TAB 4: DATA, EXPORT & SYNC
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                mizanCard(
                  context,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(ar ? 'نسخة واضحة من أرقامك.' : 'A clear copy of your numbers.', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal, minimumSize: const Size.fromHeight(46)),
                        icon: const Icon(Icons.picture_as_pdf_rounded),
                        label: Text(widget.isPlus ? (ar ? 'تصدير تقرير PDF احترافي' : 'Export Pro PDF Statement') : (ar ? 'تصدير PDF (Plus فقط)' : 'Export PDF (Plus Only)'), style: const TextStyle(fontWeight: FontWeight.w700)),
                        onPressed: () {
                          if (!widget.isPlus) { widget.onRequirePlus(); return; }
                          ExportService.exportProPdf(widget.data, userName: _nameCtrl.text.trim().isEmpty ? 'User' : _nameCtrl.text.trim());
                        },
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                        icon: const Icon(Icons.table_chart_outlined),
                        label: Text(ar ? 'تصدير ملف CSV (Excel)' : 'Export CSV (Excel)', style: const TextStyle(fontWeight: FontWeight.w700)),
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
                          Text(ar ? 'حالة المزامنة السحابية' : 'Cloud Sync Status', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                          Text(_hasPendingSync ? (ar ? 'توجد تعديلات محلية بانتظار الإنترنت' : 'Pending local changes') : (ar ? 'جميع بياناتك متزامنة بأمان ✓' : 'All data synced safely ✓'), style: TextStyle(fontSize: 11, color: _hasPendingSync ? MizanColors.gold : MizanColors.emerald)),
                        ],
                      ),
                      TextButton(
                        onPressed: () async {
                          final ok = await MizanBackend.flushOfflineQueue();
                          final pending = await MizanBackend.hasPendingOfflineSync();
                          if (mounted) {
                            setState(() => _hasPendingSync = pending);
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ok ? (ar ? 'تمت المزامنة بنجاح ✓' : 'Synced successfully ✓') : (ar ? 'لا يوجد اتصال بالإنترنت حالياً' : 'Currently offline'))));
                          }
                        },
                        child: Text(ar ? 'مزامنة الآن' : 'Sync Now'),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // TAB 5: SUBSCRIPTION
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                mizanCard(
                  context,
                  borderColor: widget.isPlus ? MizanColors.gold.withOpacity(0.5) : null,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(widget.isPlus ? (ar ? 'باقتك مفعّلة ✓ (PLUS)' : 'Mizan Plus Active ✓') : (ar ? 'أنت على الباقة المجانية (FREE)' : 'You are on the Free Plan'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 14),
                      if (!widget.isPlus)
                        ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: MizanColors.gold, foregroundColor: MizanColors.charcoal, minimumSize: const Size.fromHeight(46)), onPressed: widget.onRequirePlus, child: Text(ar ? 'اكتشف باقة Plus' : 'Explore Mizan Plus', style: const TextStyle(fontWeight: FontWeight.w700)))
                      else
                        OutlinedButton(
                          onPressed: () async {
                            await MizanBackend.cancelSubscription();
                            if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ar ? 'تم إلغاء الاشتراك' : 'Subscription cancelled')));
                          },
                          child: Text(ar ? 'إلغاء اشتراك Plus' : 'Cancel Plus Subscription', style: const TextStyle(color: MizanColors.danger)),
                        ),
                    ],
                  ),
                ),
              ],
            ),

            // TAB 6: ACCOUNT & DATA DELETION (RENAMED FROM DANGER ZONE)
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                mizanCard(
                  context,
                  borderColor: MizanColors.danger.withOpacity(0.45),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(Icons.delete_outline_rounded, color: MizanColors.danger, size: 36),
                      const SizedBox(height: 8),
                      Text(ar ? 'حذف الحساب والبيانات' : 'Account & Data Deletion', textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: MizanColors.danger)),
                      const SizedBox(height: 14),
                      OutlinedButton.icon(icon: const Icon(Icons.download_rounded), label: Text(ar ? 'تصدير بياناتي أولاً (CSV)' : 'Export My Data First (CSV)'), onPressed: () => ExportService.exportCsv(widget.data)),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.restart_alt_rounded, color: MizanColors.gold),
                        label: Text(ar ? 'تصفير جميع البيانات المالية' : 'Reset All Financial Data', style: const TextStyle(color: MizanColors.gold)),
                        onPressed: () async {
                          final fresh = MizanState.createDefault();
                          fresh['settings']['onboardingCompleted'] = true;
                          await widget.onSave(fresh);
                          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ar ? 'تم تصفير البيانات ✓' : 'Data reset ✓')));
                        },
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.logout_rounded, color: MizanColors.danger),
                        label: Text(ar ? 'تسجيل الخروج' : 'Sign Out', style: const TextStyle(color: MizanColors.danger)),
                        onPressed: () async {
                          await Supabase.instance.client.auth.signOut();
                          if (mounted) { Navigator.of(context).pop(); widget.onSignedOut(); }
                        },
                      ),
                      const Divider(height: 26),
                      TextField(controller: _deleteConfirmCtrl, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: ar ? 'اكتب "حذف" لتفعيل حذف الحساب نهائياً' : 'Type "DELETE" to confirm account deletion')),
                      const SizedBox(height: 10),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: MizanColors.danger, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(46)),
                        icon: const Icon(Icons.delete_forever_rounded),
                        label: Text(ar ? 'حذف الحساب نهائياً' : 'Delete Account Permanently'),
                        onPressed: (_deleteConfirmCtrl.text.trim() != 'حذف' && _deleteConfirmCtrl.text.trim().toUpperCase() != 'DELETE')
                            ? null
                            : () async {
                                final ok = await MizanBackend.deleteAccount();
                                if (ok) {
                                  try { await Supabase.instance.client.auth.signOut(); } catch (_) {}
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ar ? 'تم حذف حسابك وجميع بياناتك نهائياً ✓' : 'Account permanently deleted ✓')));
                                    Navigator.of(context).pop();
                                    widget.onSignedOut();
                                  }
                                } else if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ar ? 'تعذر حذف الحساب — تأكد من اتصالك بالإنترنت وتنفيذ كود SQL في Supabase.' : 'Could not delete account — check internet & Supabase SQL setup.')));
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
