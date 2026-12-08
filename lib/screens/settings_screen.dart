import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/models/mizan_state.dart';
import '../core/services/billing_service.dart';
import '../core/services/biometric_service.dart';
import '../core/services/export_service.dart';
import '../core/services/mizan_backend.dart';
import '../core/services/notification_service.dart';
import '../core/theme/mizan_theme.dart';
import '../widgets/mizan_badges.dart';

class SettingsScreen extends StatefulWidget {
  final bool isAr;
  final bool? isDark;
  final VoidCallback? onToggleTheme;
  final VoidCallback? onToggleLang;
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
    this.isDark,
    this.onToggleTheme,
    this.onToggleLang,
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

  Future<void> _setThemeMode(bool targetDark) async {
    final currentDark = widget.isDark ?? (Theme.of(context).brightness == Brightness.dark);
    if (currentDark == targetDark) return;
    if (widget.onToggleTheme != null) {
      widget.onToggleTheme!();
    } else {
      final next = Map<String, dynamic>.from(widget.data);
      final ns = Map<String, dynamic>.from(next['settings'] ?? {});
      ns['theme'] = targetDark ? 'dark' : 'light';
      next['settings'] = ns;
      await widget.onSave(next);
    }
  }

  Future<void> _setLanguage(bool targetAr) async {
    if (widget.isAr == targetAr) return;
    if (widget.onToggleLang != null) {
      widget.onToggleLang!();
    } else {
      final next = Map<String, dynamic>.from(widget.data);
      final ns = Map<String, dynamic>.from(next['settings'] ?? {});
      ns['lang'] = targetAr ? 'ar' : 'en';
      next['settings'] = ns;
      await widget.onSave(next);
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
        SnackBar(
          content: Text(
            widget.isAr
                ? 'تم حفظ صورتك الشخصية محلياً على جهازك ✓'
                : 'Profile photo saved on your device ✓',
          ),
        ),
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
    await NotificationService.scheduleDailyReminder(
      enabled: _dailyNotif,
      hour: _dailyHour,
      isAr: widget.isAr,
    );
    final pending = await MizanBackend.hasPendingOfflineSync();
    if (mounted) {
      setState(() => _hasPendingSync = pending);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.isAr ? 'تم حفظ جميع الإعدادات بنجاح ✓' : 'Settings saved successfully ✓',
          ),
        ),
      );
    }
  }

  void _openPdfPreview() {
    if (!widget.isPlus) {
      widget.onRequirePlus();
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PdfReportPreviewScreen(
          data: widget.data,
          userName: _nameCtrl.text.trim().isEmpty
              ? (widget.isAr ? 'مستخدم ميزان' : 'Mizan User')
              : _nameCtrl.text.trim(),
          userCode: '${widget.profile?['user_code'] ?? 'MZ-USER'}',
          initialIsAr: widget.isAr,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ar = widget.isAr;
    final dark = widget.isDark ?? (Theme.of(context).brightness == Brightness.dark);
    final wallets = List<Map<String, dynamic>>.from(widget.data['wallets'] ?? []);
    final firstChar =
        _nameCtrl.text.trim().isNotEmpty ? _nameCtrl.text.trim().substring(0, 1) : (ar ? 'م' : 'U');
    final hasLocalAvatar = _avatarPath != null && File(_avatarPath!).existsSync();
    final planSource = MizanState.planSource(widget.profile);
    final userCode = '${widget.profile?['user_code'] ?? 'MZ-USER'}';

    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: Column(
          children: [
            // Kiwe-Inspired Frosted Royal-Blue Profile Header
            Container(
              padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 8, 16, 14),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF061E73), MizanColors.royalBlue, Color(0xFF3B76F6)],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 19),
                      ),
                      Text(
                        ar ? 'حسابي والإعدادات' : 'Profile & Settings',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 40),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      GestureDetector(
                        onTap: _pickLocalAvatar,
                        child: Stack(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(2.5),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white.withOpacity(0.6), width: 2),
                              ),
                              child: CircleAvatar(
                                radius: 28,
                                backgroundColor: Colors.white.withOpacity(0.2),
                                backgroundImage: hasLocalAvatar ? FileImage(File(_avatarPath!)) : null,
                                child: hasLocalAvatar
                                    ? null
                                    : Text(
                                        firstChar,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 20,
                                        ),
                                      ),
                              ),
                            ),
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  color: MizanColors.emerald,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 1.5),
                                ),
                                child: const Icon(Icons.camera_alt_rounded, size: 12, color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _nameCtrl.text.trim().isEmpty
                                  ? (ar ? 'مستخدم ميزان' : 'Mizan User')
                                  : _nameCtrl.text.trim(),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '$userCode · ${widget.profile?['email'] ?? ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11, color: Color(0xFFDBEAFE)),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
                              decoration: BoxDecoration(
                                color: widget.isPlus
                                    ? MizanColors.gold.withOpacity(0.24)
                                    : Colors.white.withOpacity(0.16),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: widget.isPlus
                                      ? MizanColors.gold.withOpacity(0.6)
                                      : Colors.white30,
                                ),
                              ),
                              child: Text(
                                widget.isPlus
                                    ? (planSource == 'google_play'
                                        ? (ar ? '👑 PLUS · مشترك عبر Google Play' : '👑 PLUS · Google Play')
                                        : (ar ? '👑 PLUS · مفعّل من الإدارة' : '👑 PLUS · Admin Granted'))
                                    : (ar ? 'الباقة المجانية (FREE)' : 'Free Plan (FREE)'),
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: widget.isPlus ? MizanColors.gold : Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Scrollable Frosted Section Tabs
                  TabBar(
                    controller: _tabCtrl,
                    isScrollable: true,
                    dividerColor: Colors.transparent,
                    indicator: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    indicatorSize: TabBarIndicatorSize.tab,
                    labelColor: MizanColors.royalBlueDark,
                    unselectedLabelColor: Colors.white.withOpacity(0.85),
                    labelStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                    tabs: [
                      Tab(text: ar ? 'المظهر وحسابي' : 'Theme & Profile'),
                      Tab(text: ar ? 'الأمان والبصمة' : 'Security'),
                      Tab(text: ar ? 'الإشعارات' : 'Alerts'),
                      Tab(text: ar ? 'تقرير PDF والبيانات' : 'PDF & Export'),
                      Tab(text: ar ? 'الاشتراك' : 'Subscription'),
                      Tab(text: ar ? 'حذف الحساب' : 'Delete Account'),
                    ],
                  ),
                ],
              ),
            ),

            Expanded(
              child: TabBarView(
                controller: _tabCtrl,
                children: [
                  // ==================== TAB 1: THEME, LANGUAGE & ACCOUNT ====================
                  ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      // Prominent Theme (Light/Dark) & Language (Arabic/English) Switcher Card!
                      mizanCard(
                        context,
                        borderColor: MizanColors.royalBlue.withOpacity(0.28),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                const MizanGlossyIconTile(
                                  icon: Icons.palette_rounded,
                                  color: MizanColors.royalBlue,
                                  size: 38,
                                  iconSize: 19,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        ar ? 'المظهر ولغة التطبيق' : 'Appearance & App Language',
                                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                                      ),
                                      Text(
                                        ar
                                            ? 'حوّل فوراً بين الوضع النهاري والليلي أو العربية والإنجليزية'
                                            : 'Switch instantly between Light/Dark mode and Arabic/English',
                                        style: TextStyle(fontSize: 11, color: MizanColors.muted(context)),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            // Day / Night Mode Segmented Switcher
                            Text(
                              ar ? 'وضع الإضاءة (النهاري / الليلي)' : 'Theme Mode (Day / Night)',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: MizanColors.muted(context),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: dark ? MizanColors.charcoal : MizanColors.lightBg,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: () => _setThemeMode(false),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(vertical: 11),
                                        decoration: BoxDecoration(
                                          color: !dark ? MizanColors.royalBlue : Colors.transparent,
                                          borderRadius: BorderRadius.circular(13),
                                        ),
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              Icons.wb_sunny_rounded,
                                              size: 16,
                                              color: !dark ? Colors.white : MizanColors.muted(context),
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              ar ? 'الوضع النهاري' : 'Light Mode',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w800,
                                                color: !dark ? Colors.white : MizanColors.muted(context),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: () => _setThemeMode(true),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(vertical: 11),
                                        decoration: BoxDecoration(
                                          color: dark ? MizanColors.royalBlue : Colors.transparent,
                                          borderRadius: BorderRadius.circular(13),
                                        ),
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              Icons.nightlight_round,
                                              size: 16,
                                              color: dark ? MizanColors.gold : MizanColors.muted(context),
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              ar ? 'الوضع الليلي' : 'Dark Mode',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w800,
                                                color: dark ? Colors.white : MizanColors.muted(context),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),

                            // Arabic / English Segmented Switcher
                            Text(
                              ar ? 'لغة الواجهة والتقارير' : 'Interface & Report Language',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: MizanColors.muted(context),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: dark ? MizanColors.charcoal : MizanColors.lightBg,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: () => _setLanguage(true),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(vertical: 11),
                                        decoration: BoxDecoration(
                                          color: ar ? MizanColors.emerald : Colors.transparent,
                                          borderRadius: BorderRadius.circular(13),
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          'العربية (RTL)',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                            color: ar ? Colors.white : MizanColors.muted(context),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: () => _setLanguage(false),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(vertical: 11),
                                        decoration: BoxDecoration(
                                          color: !ar ? MizanColors.emerald : Colors.transparent,
                                          borderRadius: BorderRadius.circular(13),
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          'English (LTR)',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                            color: !ar ? Colors.white : MizanColors.muted(context),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      mizanCard(
                        context,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              ar ? 'البيانات الشخصية والعملة' : 'Personal Info & Currency',
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _nameCtrl,
                              decoration: InputDecoration(labelText: ar ? 'الاسم الكامل' : 'Full Name'),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: DropdownButtonFormField<String>(
                                    value: _country,
                                    items: _countries
                                        .map((c) => DropdownMenuItem(
                                            value: c, child: Text(c, style: const TextStyle(fontSize: 13))))
                                        .toList(),
                                    onChanged: (v) => setState(() => _country = v ?? 'مصر'),
                                    decoration: InputDecoration(labelText: ar ? 'البلد' : 'Country'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: DropdownButtonFormField<String>(
                                    value: _currency,
                                    items: _currencies
                                        .map((c) => DropdownMenuItem(
                                            value: c, child: Text(c, style: const TextStyle(fontSize: 13))))
                                        .toList(),
                                    onChanged: (v) => setState(() => _currency = v ?? 'EGP'),
                                    decoration: InputDecoration(labelText: ar ? 'العملة الأساسية' : 'Currency'),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _ageCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: InputDecoration(labelText: ar ? 'العمر' : 'Age'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: DropdownButtonFormField<String>(
                                    value: _gender,
                                    items: [
                                      DropdownMenuItem(value: 'male', child: Text(ar ? 'ذكر' : 'Male')),
                                      DropdownMenuItem(value: 'female', child: Text(ar ? 'أنثى' : 'Female')),
                                    ],
                                    onChanged: (v) => setState(() => _gender = v ?? 'male'),
                                    decoration: InputDecoration(labelText: ar ? 'النوع' : 'Gender'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      mizanCard(
                        context,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              ar ? 'الدخل والمرتب الشهري التلقائي' : 'Income & Auto-Salary',
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _incomeCtrl,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: ar ? 'الدخل / المرتب الشهري ($_currency)' : 'Monthly Income ($_currency)',
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _savingsCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: InputDecoration(
                                      labelText: ar ? 'الادخار المحجوز' : 'Reserved Savings',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextField(
                                    controller: _workHoursCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: InputDecoration(
                                      labelText: ar ? 'ساعات العمل/شهر' : 'Work Hours/mo',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                ar ? 'تذكير نزول المرتب التلقائي' : 'Auto-Salary Reminder',
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                              ),
                              activeColor: MizanColors.royalBlue,
                              value: _autoSalary,
                              onChanged: (v) => setState(() => _autoSalary = v),
                            ),
                            if (_autoSalary) ...[
                              TextField(
                                controller: _paydayCtrl,
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  labelText: ar ? 'يوم القبض كل شهر (1 - 31)' : 'Payday (1 - 31)',
                                ),
                              ),
                              if (wallets.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                DropdownButtonFormField<String>(
                                  value: _salaryWalletId,
                                  items: wallets
                                      .map((w) => DropdownMenuItem(
                                          value: '${w['id']}',
                                          child: Text(MizanState.tWallet('${w['name']}', ar),
                                              style: const TextStyle(fontSize: 13))))
                                      .toList(),
                                  onChanged: (v) => setState(() => _salaryWalletId = v ?? _salaryWalletId),
                                  decoration: InputDecoration(
                                    labelText: ar ? 'محفظة استلام المرتب' : 'Salary Wallet',
                                  ),
                                ),
                              ],
                            ],
                            const SizedBox(height: 14),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: MizanColors.royalBlue,
                                foregroundColor: Colors.white,
                                minimumSize: const Size.fromHeight(50),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              ),
                              onPressed: _saveSettings,
                              child: Text(
                                ar ? 'حفظ التعديلات ✓' : 'Save Changes ✓',
                                style: const TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  // ==================== TAB 2: SECURITY & PRIVACY BLUR ====================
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
                              title: Text(
                                ar ? 'قفل التطبيق بالبصمة ورمز PIN' : 'Lock App with Biometrics & PIN',
                                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                              ),
                              subtitle: Text(
                                ar
                                    ? 'محفوظ محلياً على جهازك ولا يُلغى عند المزامنة'
                                    : 'Saved locally on device — never resets',
                                style: TextStyle(fontSize: 11, color: MizanColors.muted(context)),
                              ),
                              activeColor: MizanColors.royalBlue,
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
                            TextField(
                              controller: _pinCtrl,
                              maxLength: 4,
                              obscureText: true,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: ar ? 'رمز PIN احتياطي (4 أرقام)' : 'Backup PIN (4 digits)',
                              ),
                            ),
                            const Divider(height: 24),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                ar
                                    ? 'تضبيب الأرقام المالية بهزّ الهاتف (Shake to Blur)'
                                    : 'Shake Phone to Blur Financial Numbers',
                                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                              ),
                              subtitle: Text(
                                ar
                                    ? 'يعمل بجانب زر العين 👁️ في الرئيسية لإخفاء أرصدتك فوراً أمام أي شخص بجانبك'
                                    : 'Works alongside the Eye button 👁️ on Home to blur balances in public',
                                style: TextStyle(fontSize: 11, color: MizanColors.muted(context)),
                              ),
                              activeColor: MizanColors.emerald,
                              value: _shakeToHide,
                              onChanged: (v) => setState(() => _shakeToHide = v),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: MizanColors.royalBlue,
                                foregroundColor: Colors.white,
                                minimumSize: const Size.fromHeight(48),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              ),
                              onPressed: _saveSettings,
                              child: Text(
                                ar ? 'حفظ إعدادات الأمان ✓' : 'Save Security Settings ✓',
                                style: const TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  // ==================== TAB 3: NOTIFICATIONS ====================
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
                              title: Text(
                                ar ? 'التذكير اليومي (يعمل بدون إنترنت)' : 'Daily Offline Reminder',
                                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                              ),
                              activeColor: MizanColors.royalBlue,
                              value: _dailyNotif,
                              onChanged: (v) async {
                                if (v) await NotificationService.requestPermission();
                                setState(() => _dailyNotif = v);
                              },
                            ),
                            if (_dailyNotif)
                              DropdownButtonFormField<int>(
                                value: _dailyHour,
                                items: [18, 19, 20, 21, 22, 23]
                                    .map((h) => DropdownMenuItem(
                                        value: h,
                                        child: Text(ar ? 'الساعة $h:00 مساءً' : '$h:00 PM')))
                                    .toList(),
                                onChanged: (v) => setState(() => _dailyHour = v ?? 21),
                                decoration: InputDecoration(
                                  labelText: ar ? 'موعد التذكير اليومي' : 'Reminder Hour',
                                ),
                              ),
                            const Divider(height: 22),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                ar ? 'تنبيهات الميزانية الذكية (80% / 100%)' : 'Smart Budget Alerts (80% / 100%)',
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                              ),
                              activeColor: MizanColors.royalBlue,
                              value: _budgetNotif,
                              onChanged: (v) => setState(() => _budgetNotif = v),
                            ),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                ar ? 'تذكير الفواتير والاشتراكات' : 'Bills & Subscriptions Reminder',
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                              ),
                              activeColor: MizanColors.royalBlue,
                              value: _billsNotif,
                              onChanged: (v) => setState(() => _billsNotif = v),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: MizanColors.royalBlue,
                                foregroundColor: Colors.white,
                                minimumSize: const Size.fromHeight(48),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              ),
                              onPressed: _saveSettings,
                              child: Text(
                                ar ? 'حفظ وجدولة الإشعارات ✓' : 'Save & Schedule Notifications ✓',
                                style: const TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton(
                              onPressed: () => NotificationService.showInstant(
                                title: ar ? 'تجربة إشعار ميزان AI' : 'Mizan AI Test Alert',
                                body: ar
                                    ? 'الإشعارات المحلية تعمل بنجاح على جهازك ✓'
                                    : 'Local notifications are working ✓',
                              ),
                              child: Text(ar ? 'إرسال إشعار تجريبي الآن' : 'Send Test Notification Now'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  // ==================== TAB 4: 2-PAGE A4 PDF REPORT & DATA EXPORT ====================
                  ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      mizanCard(
                        context,
                        borderColor: MizanColors.royalBlue.withOpacity(0.32),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                const MizanGlossyIconTile(
                                  icon: Icons.picture_as_pdf_rounded,
                                  color: MizanColors.royalBlue,
                                  size: 42,
                                  iconSize: 21,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        ar
                                            ? 'التقرير المالي الشهري وكشف الحساب (A4 PDF)'
                                            : 'Executive Monthly & Transactions Report (A4 PDF)',
                                        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                                      ),
                                      Text(
                                        ar
                                            ? 'تقرير رسمي من صفحتين باللغتين العربية والإنجليزية جاهز للطباعة والمشاركة'
                                            : 'Print-ready 2-page A4 statement in Arabic & English',
                                        style: TextStyle(fontSize: 11, color: MizanColors.muted(context)),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: MizanColors.royalBlue,
                                foregroundColor: Colors.white,
                                minimumSize: const Size.fromHeight(50),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              ),
                              icon: const Icon(Icons.visibility_rounded, size: 19),
                              label: Text(
                                widget.isPlus
                                    ? (ar ? 'معاينة وطباعة تقرير الـ PDF (عربي / EN)' : 'Preview & Print A4 PDF Report')
                                    : (ar ? 'معاينة تقرير PDF (لمشتركي Plus)' : 'Preview PDF Report (Plus Only)'),
                                style: const TextStyle(fontWeight: FontWeight.w800),
                              ),
                              onPressed: _openPdfPreview,
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              ),
                              icon: const Icon(Icons.share_rounded, size: 18),
                              label: Text(
                                ar ? 'مشاركة التقرير PDF مباشرة' : 'Share PDF Statement Directly',
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              onPressed: () {
                                if (!widget.isPlus) {
                                  widget.onRequirePlus();
                                  return;
                                }
                                ExportService.exportProPdf(
                                  widget.data,
                                  userName: _nameCtrl.text.trim().isEmpty ? 'User' : _nameCtrl.text.trim(),
                                  userCode: userCode,
                                  isArOverride: ar,
                                );
                              },
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              ),
                              icon: const Icon(Icons.table_chart_outlined, size: 18),
                              label: Text(
                                ar ? 'تصدير جدول المعاملات CSV (Excel)' : 'Export Transactions CSV (Excel)',
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              onPressed: () => ExportService.exportCsv(widget.data),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      mizanCard(
                        context,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    ar ? 'حالة المزامنة السحابية' : 'Cloud Sync Status',
                                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _hasPendingSync
                                        ? (ar ? 'توجد تعديلات محلية بانتظار الإنترنت' : 'Pending local changes')
                                        : (ar ? 'جميع بياناتك متزامنة ومشفرة بأمان ✓' : 'All data synced safely ✓'),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: _hasPendingSync ? MizanColors.gold : MizanColors.emerald,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () async {
                                final ok = await MizanBackend.flushOfflineQueue();
                                final pending = await MizanBackend.hasPendingOfflineSync();
                                if (mounted) {
                                  setState(() => _hasPendingSync = pending);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        ok
                                            ? (ar ? 'تمت المزامنة السحابية بنجاح ✓' : 'Synced successfully ✓')
                                            : (ar ? 'أنت غير متصل بالإنترنت حالياً' : 'Currently offline'),
                                      ),
                                    ),
                                  );
                                }
                              },
                              icon: const Icon(Icons.sync_rounded, size: 18),
                              label: Text(ar ? 'مزامنة الآن' : 'Sync Now'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  // ==================== TAB 5: GOOGLE PLAY & ADMIN SUBSCRIPTION ====================
                  ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      mizanCard(
                        context,
                        borderColor: widget.isPlus ? MizanColors.royalBlue.withOpacity(0.45) : null,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                MizanGlossyIconTile(
                                  icon: Icons.workspace_premium_rounded,
                                  color: widget.isPlus ? MizanColors.emerald : MizanColors.royalBlue,
                                  size: 42,
                                  iconSize: 22,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        widget.isPlus
                                            ? (ar ? 'باقة Mizan Plus مفعّلة ✓' : 'Mizan Plus Active ✓')
                                            : (ar ? 'أنت على الباقة المجانية (FREE)' : 'You are on the Free Plan'),
                                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                                      ),
                                      Text(
                                        widget.isPlus
                                            ? (planSource == 'google_play'
                                                ? (ar
                                                    ? 'مصدر التفعيل: اشتراك Google Play التلقائي'
                                                    : 'Source: Automated Google Play Billing')
                                                : (ar
                                                    ? 'مصدر التفعيل: منح إداري مباشر من الإدارة'
                                                    : 'Source: Protected Admin Plan Grant'))
                                            : (ar
                                                ? 'اشترك تلقائياً عبر متجر Google Play لفتح كل الميزات'
                                                : 'Subscribe automatically via Google Play to unlock all features'),
                                        style: TextStyle(fontSize: 11.5, color: MizanColors.muted(context)),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            if (!widget.isPlus)
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: MizanColors.playGreen,
                                  foregroundColor: Colors.white,
                                  minimumSize: const Size.fromHeight(50),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                ),
                                icon: const Icon(Icons.shop_two_rounded, size: 20),
                                onPressed: widget.onRequirePlus,
                                label: Text(
                                  ar ? 'الاشتراك التلقائي عبر Google Play' : 'Subscribe via Google Play',
                                  style: const TextStyle(fontWeight: FontWeight.w800),
                                ),
                              ),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(46),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              ),
                              icon: const Icon(Icons.restore_rounded, size: 18),
                              onPressed: () async {
                                final msg = await BillingService.restorePurchases(
                                  currentProfile: widget.profile,
                                  isAr: ar,
                                );
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
                                }
                              },
                              label: Text(
                                ar ? 'استعادة مشتريات Google Play' : 'Restore Google Play Purchases',
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  // ==================== TAB 6: ACCOUNT & DATA DELETION ====================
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
                            Text(
                              ar ? 'حذف الحساب والبيانات' : 'Account & Data Deletion',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: MizanColors.danger,
                              ),
                            ),
                            const SizedBox(height: 14),
                            OutlinedButton.icon(
                              icon: const Icon(Icons.download_rounded),
                              label: Text(ar ? 'تصدير بياناتي أولاً (CSV)' : 'Export My Data First (CSV)'),
                              onPressed: () => ExportService.exportCsv(widget.data),
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              icon: const Icon(Icons.restart_alt_rounded, color: MizanColors.royalBlue),
                              label: Text(
                                ar ? 'تصفير جميع البيانات المالية' : 'Reset All Financial Data',
                                style: const TextStyle(color: MizanColors.royalBlue, fontWeight: FontWeight.w700),
                              ),
                              onPressed: () async {
                                final fresh = MizanState.createDefault();
                                fresh['settings']['onboardingCompleted'] = true;
                                await widget.onSave(fresh);
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(ar ? 'تم تصفير البيانات ✓' : 'Data reset ✓')),
                                  );
                                }
                              },
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              icon: const Icon(Icons.logout_rounded, color: MizanColors.danger),
                              label: Text(
                                ar ? 'تسجيل الخروج' : 'Sign Out',
                                style: const TextStyle(color: MizanColors.danger, fontWeight: FontWeight.w700),
                              ),
                              onPressed: () async {
                                await Supabase.instance.client.auth.signOut();
                                if (mounted) {
                                  Navigator.of(context).pop();
                                  widget.onSignedOut();
                                }
                              },
                            ),
                            const Divider(height: 26),
                            TextField(
                              controller: _deleteConfirmCtrl,
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                labelText: ar
                                    ? 'اكتب "حذف" لتفعيل حذف الحساب نهائياً'
                                    : 'Type "DELETE" to confirm account deletion',
                              ),
                            ),
                            const SizedBox(height: 10),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: MizanColors.danger,
                                foregroundColor: Colors.white,
                                minimumSize: const Size.fromHeight(48),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              ),
                              icon: const Icon(Icons.delete_forever_rounded),
                              label: Text(
                                ar ? 'حذف الحساب نهائياً' : 'Delete Account Permanently',
                                style: const TextStyle(fontWeight: FontWeight.w800),
                              ),
                              onPressed: (_deleteConfirmCtrl.text.trim() != 'حذف' &&
                                      _deleteConfirmCtrl.text.trim().toUpperCase() != 'DELETE')
                                  ? null
                                  : () async {
                                      final ok = await MizanBackend.deleteAccount();
                                      if (ok) {
                                        try {
                                          await Supabase.instance.client.auth.signOut();
                                        } catch (_) {}
                                        if (mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                ar
                                                    ? 'تم حذف حسابك وجميع بياناتك نهائياً ✓'
                                                    : 'Account permanently deleted ✓',
                                              ),
                                            ),
                                          );
                                          Navigator.of(context).pop();
                                          widget.onSignedOut();
                                        }
                                      } else if (mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              ar
                                                  ? 'تعذر حذف الحساب — تحقق من اتصالك بالإنترنت.'
                                                  : 'Could not delete account — check internet connection.',
                                            ),
                                          ),
                                        );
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
          ],
        ),
      ),
    );
  }
}
