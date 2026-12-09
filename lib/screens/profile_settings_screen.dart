import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/config/app_config.dart';
import '../core/models/finance_engine.dart';
import '../core/services/cloud_sync_service.dart';
import '../core/services/device_services.dart';
import '../core/services/pdf_report_service.dart';
import '../core/theme/app_theme.dart';

/// Frosted Royal-Blue Profile & Settings Screen matching Figma `9:519` & `47:1085`.
class ProfileSettingsScreen extends StatefulWidget {
  final Map<String, dynamic> state;
  final Map<String, dynamic>? profile;
  final Map<String, dynamic> remoteSettings;
  final String? localAvatarPath;
  final ValueChanged<Map<String, dynamic>> onUpdateState;
  final ValueChanged<String?> onUpdateAvatar;
  final VoidCallback onOpenPlusPaywall;
  final VoidCallback onOpenPdfPreview;
  final VoidCallback onOpenAboutPrivacy;
  final VoidCallback onSignedOut;

  const ProfileSettingsScreen({
    super.key,
    required this.state,
    required this.profile,
    required this.remoteSettings,
    required this.localAvatarPath,
    required this.onUpdateState,
    required this.onUpdateAvatar,
    required this.onOpenPlusPaywall,
    required this.onOpenPdfPreview,
    required this.onOpenAboutPrivacy,
    required this.onSignedOut,
  });

  @override
  State<ProfileSettingsScreen> createState() => _ProfileSettingsScreenState();
}

class _ProfileSettingsScreenState extends State<ProfileSettingsScreen> {
  late Map<String, dynamic> _localState;
  String? _avatarPath;

  @override
  void initState() {
    super.initState();
    _localState = FinanceEngine.normalizeState(widget.state);
    _avatarPath = widget.localAvatarPath;
  }

  @override
  void didUpdateWidget(covariant ProfileSettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _localState = FinanceEngine.normalizeState(widget.state);
    _avatarPath = widget.localAvatarPath;
  }

  void _commit(Map<String, dynamic> patch) {
    final next = <String, dynamic>{..._localState, ...patch};
    setState(() => _localState = next);
    widget.onUpdateState(next);
  }

  Future<void> _pickLocalAvatar() async {
    try {
      final picker = ImagePicker();
      final img = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 600,
        imageQuality: 82,
      );
      if (img == null) return;
      await CloudSyncService.instance.saveLocalAvatarPath(img.path);
      if (!mounted) return;
      setState(() => _avatarPath = img.path);
      widget.onUpdateAvatar(img.path);
    } catch (_) {}
  }

  String _initials(String name) {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();
    if (parts.isEmpty) return 'M';
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    return '${parts.first.characters.first}${parts[1].characters.first}'
        .toUpperCase();
  }

  void _openPersonalInfoSheet(bool isAr) {
    final nameCtrl = TextEditingController(
      text: (_localState['userName'] ?? '').toString(),
    );
    final salaryCtrl = TextEditingController(
      text: FinanceEngine.asDouble(_localState['monthlySalary']) > 0
          ? FinanceEngine.asDouble(_localState['monthlySalary'])
              .toStringAsFixed(0)
          : '',
    );
    final salaryDayCtrl = TextEditingController(
      text: FinanceEngine.asInt(_localState['salaryDay'], 1).toString(),
    );
    final savingsCtrl = TextEditingController(
      text: FinanceEngine.asDouble(_localState['savingsTargetMonthly']) > 0
          ? FinanceEngine.asDouble(_localState['savingsTargetMonthly'])
              .toStringAsFixed(0)
          : '',
    );
    var currency = (_localState['currency'] ?? 'EGP').toString();
    var autoSalary = _localState['autoSalaryEnabled'] != false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            return Container(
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
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      isAr
                          ? 'بياناتي والراتب والعملة'
                          : 'Personal Info, Salary & Currency',
                      style: TextStyle(
                        color: ctx.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 14),
                    _sheetInput(
                      ctx,
                      label: isAr ? 'الاسم المعروض' : 'Display Name',
                      ctrl: nameCtrl,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      isAr ? 'العملة الأساسية' : 'Currency',
                      style: TextStyle(
                        color: ctx.textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: ['EGP', 'SAR', 'AED', 'USD', 'KWD'].map((c) {
                        final sel = currency == c;
                        return ChoiceChip(
                          label: Text(c),
                          selected: sel,
                          selectedColor: MizanColors.royalPrimary,
                          labelStyle: TextStyle(
                            color: sel ? Colors.white : ctx.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                          onSelected: (_) => setSheet(() => currency = c),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: _sheetInput(
                            ctx,
                            label: isAr ? 'الراتب الشهري' : 'Monthly Salary',
                            ctrl: salaryCtrl,
                            numeric: true,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _sheetInput(
                            ctx,
                            label: isAr ? 'يوم القبض' : 'Payday (1-28)',
                            ctrl: salaryDayCtrl,
                            numeric: true,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _sheetInput(
                      ctx,
                      label: isAr
                          ? 'الادخار الشهري المستهدف'
                          : 'Monthly Savings Target',
                      ctrl: savingsCtrl,
                      numeric: true,
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: autoSalary,
                      activeColor: MizanColors.royalPrimary,
                      title: Text(
                        isAr
                            ? 'تذكير إيداع الراتب بضغطة واحدة يوم القبض'
                            : '1-Tap Payday Salary Reminder',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onChanged: (v) => setSheet(() => autoSalary = v),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () {
                        _commit(<String, dynamic>{
                          'userName': nameCtrl.text.trim(),
                          'currency': currency,
                          'monthlySalary':
                              FinanceEngine.asDouble(salaryCtrl.text),
                          'salaryDay': FinanceEngine.asInt(
                            salaryDayCtrl.text,
                            1,
                          ).clamp(1, 28),
                          'savingsTargetMonthly':
                              FinanceEngine.asDouble(savingsCtrl.text),
                          'autoSalaryEnabled': autoSalary,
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
                        isAr ? 'حفظ التغييرات ✓' : 'Save Changes ✓',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _openSecurityPinSheet(bool isAr) {
    var bio = _localState['biometricEnabled'] == true;
    final pinCtrl = TextEditingController(
      text: (_localState['backupPin'] ?? '').toString(),
    );

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            return Container(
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
                        ? 'قفل البصمة ورمز الـ PIN الاحتياطي'
                        : 'Biometric Lock & 4-Digit Backup PIN',
                    style: TextStyle(
                      color: ctx.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: bio,
                    activeColor: MizanColors.royalPrimary,
                    title: Text(
                      isAr
                          ? 'تفعيل قفل البصمة عند فتح التطبيق'
                          : 'Require Biometric / PIN on App Launch',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onChanged: (v) => setSheet(() => bio = v),
                  ),
                  const SizedBox(height: 10),
                  _sheetInput(
                    ctx,
                    label: isAr
                        ? 'رمز PIN احتياطي (4 أرقام)'
                        : '4-Digit Backup PIN',
                    ctrl: pinCtrl,
                    numeric: true,
                    maxLength: 4,
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton(
                    onPressed: () {
                      final pin = pinCtrl.text.trim();
                      if (pin.isNotEmpty && pin.length != 4) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              isAr
                                  ? 'رمز الـ PIN يجب أن يتكون من 4 أرقام.'
                                  : 'PIN must be exactly 4 digits.',
                            ),
                          ),
                        );
                        return;
                      }
                      _commit(<String, dynamic>{
                        'biometricEnabled': bio,
                        'backupPin': pin,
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
                      isAr ? 'تأكيد إعدادات الأمان ✓' : 'Save Security ✓',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _openAlertsSheet(bool isAr) {
    var enabled = _localState['dailyReminderEnabled'] != false;
    var hour = FinanceEngine.asInt(_localState['dailyReminderHour'], 21)
        .clamp(0, 23);

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            return Container(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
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
                        ? 'التنبيهات المحلية الذكية (بدون إنترنت)'
                        : 'Smart Offline Daily Reminders',
                    style: TextStyle(
                      color: ctx.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: enabled,
                    activeColor: MizanColors.royalPrimary,
                    title: Text(
                      isAr
                          ? 'تذكير يومي لتسجيل مصروفات اليوم'
                          : 'Daily check-in reminder',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onChanged: (v) => setSheet(() => enabled = v),
                  ),
                  if (enabled) ...[
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isAr ? 'موعد التذكير اليومي:' : 'Reminder Hour:',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        DropdownButton<int>(
                          value: hour,
                          items: [18, 19, 20, 21, 22, 23]
                              .map(
                                (h) => DropdownMenuItem<int>(
                                  value: h,
                                  child: Text('$h:00'),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setSheet(() => hour = v);
                          },
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  ElevatedButton(
                    onPressed: () async {
                      _commit(<String, dynamic>{
                        'dailyReminderEnabled': enabled,
                        'dailyReminderHour': hour,
                      });
                      await LocalAlertService.syncDailyReminder(
                        enabled: enabled,
                        hour: hour,
                        isAr: isAr,
                      );
                      if (ctx.mounted) Navigator.of(ctx).pop();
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
                      isAr ? 'حفظ التنبيهات ✓' : 'Save Alerts ✓',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _openDataAndDeleteSheet(bool isAr) {
    final confirmCtrl = TextEditingController();
    var deleting = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            final expectedWord = isAr ? 'حذف' : 'DELETE';
            final canDelete =
                confirmCtrl.text.trim().toUpperCase() == expectedWord.toUpperCase();

            return Container(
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
                        ? 'إدارة البيانات أو حذف الحساب نهائياً'
                        : 'Data Management & Account Deletion',
                    style: const TextStyle(
                      color: MizanColors.rose,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () {
                      final fresh = FinanceEngine.createInitialState();
                      fresh['lang'] = _localState['lang'];
                      fresh['theme'] = _localState['theme'];
                      fresh['userName'] = _localState['userName'];
                      fresh['onboardingCompleted'] = true;
                      fresh['acceptedPolicyVersion'] =
                          _localState['acceptedPolicyVersion'];
                      _commit(fresh);
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            isAr
                                ? 'تم تصفير سجل المعاملات والأرصدة لبداية جديدة ✓'
                                : 'Financial records reset cleanly ✓',
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.restart_alt_rounded),
                    label: Text(
                      isAr
                          ? 'تصفير المعاملات والأرصدة فقط (مع بقاء الحساب)'
                          : 'Reset Financial Records Only (Keep Account)',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const Divider(height: 26),
                  Text(
                    isAr
                        ? 'لحذف حسابك وجميع بياناتك السحابية والمحلية نهائياً بلا رجعة، اكتب كلمة "$expectedWord" في المربع أدناه:'
                        : 'To permanently delete your account and all cloud/local data, type "$expectedWord" below:',
                    style: TextStyle(
                      color: ctx.textMuted,
                      fontSize: 12.5,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: confirmCtrl,
                    onChanged: (_) => setSheet(() {}),
                    decoration: InputDecoration(
                      hintText: expectedWord,
                      filled: true,
                      fillColor: ctx.chipColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton(
                    onPressed: (!canDelete || deleting)
                        ? null
                        : () async {
                            setSheet(() => deleting = true);
                            await CloudSyncService.instance
                                .permanentlyDeleteAccount();
                            if (!mounted) return;
                            Navigator.of(ctx).pop();
                            widget.onSignedOut();
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: MizanColors.rose,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                    child: Text(
                      deleting
                          ? (isAr ? 'جاري الحذف النهائي...' : 'Deleting...')
                          : (isAr
                              ? 'حذف الحساب وجميع البيانات نهائياً'
                              : 'Permanently Delete Account & Data'),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _sheetInput(
    BuildContext ctx, {
    required String label,
    required TextEditingController ctrl,
    bool numeric = false,
    int? maxLength,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: ctx.textPrimary,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 5),
        TextField(
          controller: ctrl,
          maxLength: maxLength,
          keyboardType: numeric
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.text,
          decoration: InputDecoration(
            counterText: '',
            filled: true,
            fillColor: ctx.chipColor,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = (_localState['lang'] ?? 'ar') == 'ar';
    final isDarkTheme = (_localState['theme'] ?? 'light') == 'dark';
    final currency = (_localState['currency'] ?? 'EGP').toString();
    final isPlus = FinanceEngine.isPlusUser(widget.profile);
    final planSource = FinanceEngine.planSourceLabel(widget.profile, isAr);
    final displayName =
        ((_localState['userName'] ?? widget.profile?['full_name'] ?? '')
                .toString()
                .trim()
                .isNotEmpty)
            ? (_localState['userName'] ?? widget.profile?['full_name'])
                .toString()
                .trim()
            : (isAr ? 'حساب ميزان AI' : 'Mizan AI User');
    final salary = FinanceEngine.asDouble(_localState['monthlySalary']);

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: isDarkTheme
                  ? const [
                      Color(0xFF041348),
                      Color(0xFF08206B),
                      Color(0xFF0B0F14),
                    ]
                  : const [
                      MizanColors.royalDarkest,
                      MizanColors.royalNavy,
                      MizanColors.royalPrimary,
                      Color(0xFF1D4ED8),
                    ],
            ),
          ),
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top Control Row (`✕`, `🌐 ع / EN`, `☀️ / 🌙`)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _circleHeaderBtn(
                        icon: Icons.close_rounded,
                        onTap: () => Navigator.of(context).maybePop(),
                      ),
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () => _commit(<String, dynamic>{
                              'lang': isAr ? 'en' : 'ar',
                            }),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(99),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.25),
                                ),
                              ),
                              child: Text(
                                isAr ? '🌐 EN' : '🌐 عربي',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _circleHeaderBtn(
                            icon: isDarkTheme
                                ? Icons.wb_sunny_rounded
                                : Icons.nightlight_round,
                            onTap: () => _commit(<String, dynamic>{
                              'theme': isDarkTheme ? 'light' : 'dark',
                            }),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Centered Local Avatar + Camera Badge
                  Center(
                    child: GestureDetector(
                      onTap: _pickLocalAvatar,
                      child: Stack(
                        children: [
                          Container(
                            width: 86,
                            height: 86,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                colors: [
                                  MizanColors.emerald,
                                  Color(0xFF059669),
                                ],
                              ),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.7),
                                width: 2.5,
                              ),
                              image: (_avatarPath != null &&
                                      File(_avatarPath!).existsSync())
                                  ? DecorationImage(
                                      image: FileImage(File(_avatarPath!)),
                                      fit: BoxFit.cover,
                                    )
                                  : null,
                            ),
                            alignment: Alignment.center,
                            child: (_avatarPath == null ||
                                    !File(_avatarPath!).existsSync())
                                ? Text(
                                    _initials(displayName),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 26,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  )
                                : null,
                          ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: MizanColors.royalNavy,
                                  width: 1.5,
                                ),
                              ),
                              child: const Icon(
                                Icons.camera_alt_rounded,
                                size: 15,
                                color: MizanColors.royalNavy,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    displayName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    salary > 0
                        ? (isAr
                            ? 'الدخل الشهري: ${FinanceEngine.formatCurrency(salary, currency, true)} · العملة: $currency'
                            : 'Monthly Income: ${FinanceEngine.formatCurrency(salary, currency, false)} · $currency')
                        : (isAr
                            ? 'العملة الأساسية: $currency · الصورة محفوظة على جهازك فقط'
                            : 'Primary Currency: $currency · Photo stored locally on device'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.78),
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Plan Pill CTA -> Google Play Plus Screen
                  Center(
                    child: GestureDetector(
                      onTap: widget.onOpenPlusPaywall,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isPlus
                              ? MizanColors.gold.withValues(alpha: 0.22)
                              : Colors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(
                            color: isPlus
                                ? MizanColors.goldSoft
                                : Colors.white.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              isPlus
                                  ? (isAr
                                      ? '👑 باقتك الحالية: Mizan Plus'
                                      : '👑 Active Plan: Mizan Plus')
                                  : (isAr
                                      ? '✨ الباقة المجانية — ترقية عبر Google Play'
                                      : '✨ Free Plan — Upgrade via Google Play'),
                              style: TextStyle(
                                color: isPlus
                                    ? MizanColors.goldSoft
                                    : Colors.white,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 12,
                              color:
                                  isPlus ? MizanColors.goldSoft : Colors.white,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isAr ? 'المصدر: $planSource' : 'Source: $planSource',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.72),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 18),

                  // 4-Icon Frosted Quick Dock
                  FrostedGlassBox(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 14,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _dockAction(
                          icon: Icons.person_outline_rounded,
                          label: isAr ? 'بياناتي' : 'My Info',
                          onTap: () => _openPersonalInfoSheet(isAr),
                        ),
                        _dockAction(
                          icon: Icons.fingerprint_rounded,
                          label: isAr ? 'الأمان وPIN' : 'Security',
                          onTap: () => _openSecurityPinSheet(isAr),
                        ),
                        _dockAction(
                          icon: Icons.notifications_active_outlined,
                          label: isAr ? 'الإشعارات' : 'Alerts',
                          onTap: () => _openAlertsSheet(isAr),
                        ),
                        _dockAction(
                          icon: Icons.picture_as_pdf_outlined,
                          label: isAr ? 'تقرير PDF' : 'PDF Report',
                          onTap: widget.onOpenPdfPreview,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Prominent Theme Switcher (Light/Dark) & Language Switcher (AR/EN)
                  FrostedGlassBox(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          isAr
                              ? 'المظهر واللغة'
                              : 'Appearance & Interface Language',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Day / Night Switcher
                        Text(
                          isAr ? 'مظهر التطبيق' : 'App Theme Mode',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.8),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        _frostedSegmentedPair(
                          leftLabel: isAr ? '☀️ الوضع النهاري' : '☀️ Day (Light)',
                          leftActive: !isDarkTheme,
                          onLeft: () =>
                              _commit(<String, dynamic>{'theme': 'light'}),
                          rightLabel: isAr ? '🌙 الوضع الليلي' : '🌙 Night (Dark)',
                          rightActive: isDarkTheme,
                          onRight: () =>
                              _commit(<String, dynamic>{'theme': 'dark'}),
                        ),
                        const SizedBox(height: 14),

                        // Arabic / English Switcher
                        Text(
                          isAr ? 'لغة الواجهة' : 'Interface Language',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.8),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        _frostedSegmentedPair(
                          leftLabel: 'العربية (RTL)',
                          leftActive: isAr,
                          onLeft: () =>
                              _commit(<String, dynamic>{'lang': 'ar'}),
                          rightLabel: 'English (LTR)',
                          rightActive: !isAr,
                          onRight: () =>
                              _commit(<String, dynamic>{'lang': 'en'}),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Privacy & Security Bento
                  FrostedGlassBox(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          isAr ? 'الخصوصية والبيانات' : 'Privacy & Financial Data',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _toggleTile(
                                icon: Icons.visibility_off_outlined,
                                title: isAr ? 'تضبيب الأرقام' : 'Blur Numbers',
                                active: _localState['privacyBlur'] == true,
                                onTap: () => _commit(<String, dynamic>{
                                  'privacyBlur':
                                      !(_localState['privacyBlur'] == true),
                                }),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _toggleTile(
                                icon: Icons.vibration_rounded,
                                title: isAr ? 'هزّ للتضبيب' : 'Shake to Blur',
                                active: _localState['shakeToBlur'] != false,
                                onTap: () => _commit(<String, dynamic>{
                                  'shakeToBlur':
                                      !(_localState['shakeToBlur'] != false),
                                }),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _frostedRowItem(
                          icon: Icons.picture_as_pdf_rounded,
                          title: isAr
                              ? 'معاينة وتصدير التقرير المالي (A4 PDF)'
                              : 'Preview & Export A4 Financial PDF',
                          onTap: widget.onOpenPdfPreview,
                        ),
                        const SizedBox(height: 8),
                        _frostedRowItem(
                          icon: Icons.table_chart_outlined,
                          title: isAr
                              ? 'تصدير سجل المعاملات لملف Excel (CSV)'
                              : 'Export Transactions Spreadsheet (CSV)',
                          onTap: () => PdfReportService.exportAndShareCsv(
                            state: _localState,
                            isAr: isAr,
                          ),
                        ),
                        const SizedBox(height: 8),
                        _frostedRowItem(
                          icon: Icons.policy_outlined,
                          title: isAr
                              ? 'عن ميزان AI وسياسة الخصوصية'
                              : 'About Mizan AI & Privacy Policy',
                          onTap: widget.onOpenAboutPrivacy,
                        ),
                        const SizedBox(height: 8),
                        _frostedRowItem(
                          icon: Icons.delete_forever_outlined,
                          title: isAr
                              ? 'تصفير البيانات أو حذف الحساب نهائياً'
                              : 'Reset Data or Delete Account',
                          danger: true,
                          onTap: () => _openDataAndDeleteSheet(isAr),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Sign Out Pill
                  OutlinedButton.icon(
                    onPressed: () async {
                      await CloudSyncService.instance.signOut();
                      widget.onSignedOut();
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.35),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                    icon: const Icon(Icons.logout_rounded, size: 19),
                    label: Text(
                      isAr ? 'تسجيل الخروج من الحساب' : 'Sign Out',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isAr
                        ? 'ميزان AI · الإصدار الأول (v${AppConfig.appVersion})'
                        : 'Mizan AI · First Release (v${AppConfig.appVersion})',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.65),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _circleHeaderBtn({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
        ),
        child: Icon(icon, color: Colors.white, size: 19),
      ),
    );
  }

  Widget _dockAction({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: Colors.white.withValues(alpha: 0.16),
            ),
            child: Icon(icon, color: Colors.white, size: 22),
          ),
          const SizedBox(height: 6),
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

  Widget _frostedSegmentedPair({
    required String leftLabel,
    required bool leftActive,
    required VoidCallback onLeft,
    required String rightLabel,
    required bool rightActive,
    required VoidCallback onRight,
  }) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: onLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: leftActive ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(99),
                ),
                alignment: Alignment.center,
                child: Text(
                  leftLabel,
                  style: TextStyle(
                    color: leftActive
                        ? MizanColors.royalNavy
                        : Colors.white.withValues(alpha: 0.82),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: onRight,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: rightActive ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(99),
                ),
                alignment: Alignment.center,
                child: Text(
                  rightLabel,
                  style: TextStyle(
                    color: rightActive
                        ? MizanColors.royalNavy
                        : Colors.white.withValues(alpha: 0.82),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _toggleTile({
    required IconData icon,
    required String title,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: active
              ? MizanColors.emerald.withValues(alpha: 0.26)
              : Colors.white.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: active
                ? MizanColors.emeraldBright
                : Colors.white.withValues(alpha: 0.2),
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: active ? MizanColors.emeraldBright : Colors.white,
              size: 20,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Icon(
              active ? Icons.check_circle_rounded : Icons.circle_outlined,
              color: active
                  ? MizanColors.emeraldBright
                  : Colors.white.withValues(alpha: 0.5),
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  Widget _frostedRowItem({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    bool danger = false,
  }) {
    final fg = danger ? const Color(0xFFFCA5A5) : Colors.white;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: danger
              ? MizanColors.rose.withValues(alpha: 0.18)
              : Colors.white.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Icon(icon, color: fg, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: fg,
                  fontSize: 12.8,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, color: fg, size: 13),
          ],
        ),
      ),
    );
  }
}
