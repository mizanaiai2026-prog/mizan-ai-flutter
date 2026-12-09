import 'package:flutter/material.dart';

import '../core/config/app_config.dart';
import '../core/models/finance_engine.dart';
import '../core/services/device_services.dart';
import '../core/services/cloud_sync_service.dart';
import '../core/theme/app_theme.dart';
import '../widgets/brand_logo.dart';

/// Login & Sign-Up Screen matching Figma Screens 10 & 11 (`14:616`).
class AuthScreen extends StatefulWidget {
  final bool isAr;
  final VoidCallback onToggleLanguage;
  final VoidCallback onAuthenticated;

  const AuthScreen({
    super.key,
    required this.isAr,
    required this.onToggleLanguage,
    required this.onAuthenticated,
  });

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isLogin = true;
  bool _obscurePassword = true;
  bool _loading = false;
  String? _errorMsg;

  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _emailCtrl.text.trim();
    final password = _passCtrl.text;
    final fullName = _nameCtrl.text.trim();

    if (email.isEmpty || !email.contains('@')) {
      setState(() {
        _errorMsg = widget.isAr
            ? 'يرجى إدخال بريد إلكتروني صحيح.'
            : 'Please enter a valid email address.';
      });
      return;
    }
    if (password.length < 6) {
      setState(() {
        _errorMsg = widget.isAr
            ? 'كلمة المرور يجب أن تكون 6 أحرف على الأقل.'
            : 'Password must be at least 6 characters.';
      });
      return;
    }
    if (!_isLogin && fullName.isEmpty) {
      setState(() {
        _errorMsg = widget.isAr
            ? 'يرجى كتابة اسمك الكامل.'
            : 'Please enter your full name.';
      });
      return;
    }

    setState(() {
      _loading = true;
      _errorMsg = null;
    });

    try {
      if (_isLogin) {
        await CloudSyncService.instance.signInWithEmail(
          email: email,
          password: password,
        );
      } else {
        await CloudSyncService.instance.signUpWithEmail(
          fullName: fullName,
          email: email,
          password: password,
        );
      }
      if (!mounted) return;
      widget.onAuthenticated();
    } catch (e) {
      if (!mounted) return;
      final errText = e.toString().toLowerCase();
      String friendly;
      if (errText.contains('invalid login') || errText.contains('credentials')) {
        friendly = widget.isAr
            ? 'البريد الإلكتروني أو كلمة المرور غير صحيحة.'
            : 'Invalid email or password.';
      } else if (errText.contains('already registered')) {
        friendly = widget.isAr
            ? 'هذا البريد مسجل بالفعل، جرّب تسجيل الدخول.'
            : 'Email is already registered. Try signing in.';
      } else {
        friendly = e.toString().replaceAll('AuthException:', '').trim();
      }
      setState(() => _errorMsg = friendly);
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _promptForgotPassword() async {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.isAr
                ? 'اكتب بريدك الإلكتروني أولاً لإرسال رابط الاستعادة.'
                : 'Enter your email first to receive a password reset link.',
          ),
        ),
      );
      return;
    }
    try {
      await CloudSyncService.instance.sendPasswordReset(email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.isAr
                ? 'تم إرسال رابط استعادة كلمة المرور إلى بريدك الإلكتروني ✓'
                : 'Password reset link sent to your email ✓',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = widget.isAr;
    return Scaffold(
      body: Stack(
        children: [
          // Top Royal-Blue Atmospheric Gradient
          Container(
            height: 360,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  MizanColors.royalDarkest,
                  MizanColors.royalNavy,
                  MizanColors.royalPrimary,
                  context.canvasColor,
                ],
                stops: const [0.0, 0.35, 0.72, 1.0],
              ),
            ),
          ),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              child: Column(
                children: [
                  // Top Language Pill
                  Align(
                    alignment:
                        isAr ? Alignment.centerLeft : Alignment.centerRight,
                    child: GestureDetector(
                      onTap: widget.onToggleLanguage,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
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
                          isAr ? '🌐 English' : '🌐 العربية',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const MizanLogo(size: 72),
                  const SizedBox(height: 16),
                  Text(
                    isAr
                        ? 'أهلاً بيك في ميزان AI 👋'
                        : 'Welcome to Mizan AI 👋',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isAr
                        ? 'سجّل دخولك لمزامنة محافظك وحساباتك بأمان تام'
                        : 'Sign in to sync your wallets and smart budgets securely',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.84),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Main White/Dark Auth Card
                  SurfaceCard(
                    borderRadius: 28,
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Segmented Pill Switcher (#0B1220 active)
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: context.chipColor,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => setState(() {
                                    _isLogin = true;
                                    _errorMsg = null;
                                  }),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 11,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _isLogin
                                          ? MizanColors.inkNavy
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      isAr ? 'تسجيل الدخول' : 'Sign In',
                                      style: TextStyle(
                                        color: _isLogin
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
                                  onTap: () => setState(() {
                                    _isLogin = false;
                                    _errorMsg = null;
                                  }),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 11,
                                    ),
                                    decoration: BoxDecoration(
                                      color: !_isLogin
                                          ? MizanColors.inkNavy
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      isAr ? 'حساب جديد' : 'Create Account',
                                      style: TextStyle(
                                        color: !_isLogin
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
                        const SizedBox(height: 18),

                        if (!_isLogin) ...[
                          _buildFieldLabel(
                            context,
                            isAr ? 'الاسم الكامل' : 'Full Name',
                          ),
                          const SizedBox(height: 6),
                          _buildInput(
                            context,
                            controller: _nameCtrl,
                            hint: isAr ? 'مثال: مصطفى سلامة' : 'e.g. Mostafa Salama',
                            icon: Icons.person_outline_rounded,
                          ),
                          const SizedBox(height: 14),
                        ],

                        _buildFieldLabel(
                          context,
                          isAr ? 'البريد الإلكتروني' : 'Email Address',
                        ),
                        const SizedBox(height: 6),
                        _buildInput(
                          context,
                          controller: _emailCtrl,
                          hint: 'name@example.com',
                          icon: Icons.alternate_email_rounded,
                          keyboardType: TextInputType.emailAddress,
                        ),
                        const SizedBox(height: 14),

                        _buildFieldLabel(
                          context,
                          isAr ? 'كلمة المرور' : 'Password',
                        ),
                        const SizedBox(height: 6),
                        _buildInput(
                          context,
                          controller: _passCtrl,
                          hint: '••••••••',
                          icon: Icons.lock_outline_rounded,
                          obscure: _obscurePassword,
                          suffix: IconButton(
                            onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              color: context.textMuted,
                              size: 20,
                            ),
                          ),
                        ),

                        if (_isLogin)
                          Align(
                            alignment: isAr
                                ? Alignment.centerLeft
                                : Alignment.centerRight,
                            child: TextButton(
                              onPressed: _promptForgotPassword,
                              child: Text(
                                isAr
                                    ? 'نسيت كلمة المرور؟'
                                    : 'Forgot Password?',
                                style: const TextStyle(
                                  color: MizanColors.royalPrimary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          )
                        else
                          const SizedBox(height: 16),

                        if (_errorMsg != null) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            margin: const EdgeInsets.only(bottom: 14),
                            decoration: BoxDecoration(
                              color: MizanColors.rose.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: MizanColors.rose.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Text(
                              _errorMsg!,
                              style: const TextStyle(
                                color: MizanColors.rose,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],

                        ElevatedButton(
                          onPressed: _loading ? null : _submit,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: MizanColors.royalPrimary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                          child: _loading
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.4,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  _isLogin
                                      ? (isAr
                                          ? 'دخول لحسابي ←'
                                          : 'Sign In to Account →')
                                      : (isAr
                                          ? 'إنشاء حساب مجاني ←'
                                          : 'Create Free Account →'),
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        size: 16,
                        color: context.textMuted,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isAr
                            ? 'مشفر بالكامل ويعمل Offline-First · v${AppConfig.appVersion}'
                            : 'Encrypted & Offline-First · v${AppConfig.appVersion}',
                        style: TextStyle(
                          color: context.textMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFieldLabel(BuildContext context, String text) {
    return Text(
      text,
      style: TextStyle(
        color: context.textPrimary,
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
      ),
    );
  }

  Widget _buildInput(
    BuildContext context, {
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    bool obscure = false,
    TextInputType? keyboardType,
    Widget? suffix,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: context.textMuted, fontSize: 13.5),
        prefixIcon: Icon(icon, color: MizanColors.royalPrimary, size: 20),
        suffixIcon: suffix,
        filled: true,
        fillColor: context.chipColor,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

/// Mandatory Privacy Policy & Terms Consent Gate (Screen 12).
class PolicyConsentScreen extends StatefulWidget {
  final bool isAr;
  final int requiredVersion;
  final String? remotePolicyText;
  final VoidCallback onAccepted;
  final VoidCallback onSignOut;

  const PolicyConsentScreen({
    super.key,
    required this.isAr,
    required this.requiredVersion,
    this.remotePolicyText,
    required this.onAccepted,
    required this.onSignOut,
  });

  @override
  State<PolicyConsentScreen> createState() => _PolicyConsentScreenState();
}

class _PolicyConsentScreenState extends State<PolicyConsentScreen> {
  bool _checked = false;

  @override
  Widget build(BuildContext context) {
    final isAr = widget.isAr;
    final policyBody = (widget.remotePolicyText ?? '').trim().isNotEmpty
        ? widget.remotePolicyText!.trim()
        : FinanceEngine.defaultPrivacyPolicy(isAr);

    return Scaffold(
      body: Column(
        children: [
          RoyalHeroHeader(
            title: isAr
                ? 'سياسة الخصوصية والشروط'
                : 'Privacy Policy & Terms',
            subtitle: isAr
                ? 'إصدار السياسة رقم #${widget.requiredVersion} · موافقة إلزامية للمتابعة'
                : 'Policy Version #${widget.requiredVersion} · Required to continue',
            onBack: widget.onSignOut,
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
              child: Column(
                children: [
                  Expanded(
                    child: SurfaceCard(
                      child: SingleChildScrollView(
                        child: Text(
                          policyBody,
                          style: TextStyle(
                            color: context.textPrimary,
                            fontSize: 13.5,
                            height: 1.75,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SurfaceCard(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    onTap: () => setState(() => _checked = !_checked),
                    child: Row(
                      children: [
                        Checkbox(
                          value: _checked,
                          activeColor: MizanColors.royalPrimary,
                          onChanged: (v) =>
                              setState(() => _checked = v ?? false),
                        ),
                        Expanded(
                          child: Text(
                            isAr
                                ? 'قرأت وأوافق على سياسة الخصوصية وشروط استخدام تطبيق ميزان AI.'
                                : 'I have read and agree to the Mizan AI Privacy Policy & Terms.',
                            style: TextStyle(
                              color: context.textPrimary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _checked ? widget.onAccepted : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: MizanColors.royalPrimary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                      child: Text(
                        isAr
                            ? 'أوافق وأدخل لمحفظتي ✓'
                            : 'Accept & Enter My Wallet ✓',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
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
}

/// 30-Second Quick Wallet & Salary Setup Onboarding (Screen 13).
class QuickOnboardingScreen extends StatefulWidget {
  final Map<String, dynamic> state;
  final void Function(Map<String, dynamic> updatedState) onFinish;

  const QuickOnboardingScreen({
    super.key,
    required this.state,
    required this.onFinish,
  });

  @override
  State<QuickOnboardingScreen> createState() => _QuickOnboardingScreenState();
}

class _QuickOnboardingScreenState extends State<QuickOnboardingScreen> {
  late String _currency;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _balanceCtrl;
  late final TextEditingController _salaryCtrl;
  late final TextEditingController _savingsCtrl;

  @override
  void initState() {
    super.initState();
    _currency = (widget.state['currency'] ?? 'EGP').toString();
    _nameCtrl = TextEditingController(
      text: (widget.state['userName'] ?? '').toString(),
    );
    _balanceCtrl = TextEditingController(text: '');
    _salaryCtrl = TextEditingController(text: '');
    _savingsCtrl = TextEditingController(text: '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _balanceCtrl.dispose();
    _salaryCtrl.dispose();
    _savingsCtrl.dispose();
    super.dispose();
  }

  void _completeSetup({bool skipped = false}) {
    final next = FinanceEngine.normalizeState(widget.state);
    next['currency'] = _currency;
    if (_nameCtrl.text.trim().isNotEmpty) {
      next['userName'] = _nameCtrl.text.trim();
    }
    if (!skipped) {
      final opening = FinanceEngine.asDouble(_balanceCtrl.text);
      final salary = FinanceEngine.asDouble(_salaryCtrl.text);
      final savings = FinanceEngine.asDouble(_savingsCtrl.text);

      final wallets = (next['wallets'] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      if (wallets.isNotEmpty) {
        wallets[0]['balance'] = opening;
      }
      next['wallets'] = wallets;
      next['monthlySalary'] = salary;
      next['savingsTargetMonthly'] = savings;
    }
    next['onboardingCompleted'] = true;
    widget.onFinish(next);
  }

  @override
  Widget build(BuildContext context) {
    final isAr = (widget.state['lang'] ?? 'ar') == 'ar';
    final openingVal = FinanceEngine.asDouble(_balanceCtrl.text);
    final savingsVal = FinanceEngine.asDouble(_savingsCtrl.text);
    final previewSafe = (openingVal - savingsVal).clamp(0.0, double.infinity);

    return Scaffold(
      body: Column(
        children: [
          RoyalHeroHeader(
            title: isAr ? 'إعداد ميزان في 30 ثانية ⚡' : '30-Second Wallet Setup ⚡',
            subtitle: isAr
                ? 'اضبط رصيدك الافتتاحي لنحسب لك المتاح للصرف بأمان'
                : 'Set your starting balance to calculate your Safe-to-Spend',
            trailing: TextButton(
              onPressed: () => _completeSetup(skipped: true),
              child: Text(
                isAr ? 'تخطي' : 'Skip',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            heroCard: FrostedGlassBox(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isAr ? 'المتاح للصرف بأمان فوراً:' : 'Instant Safe-to-Spend:',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.88),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    FinanceEngine.formatCurrency(previewSafe, _currency, isAr),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          isAr ? 'العملة الأساسية' : 'Primary Currency',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: ['EGP', 'SAR', 'AED', 'USD', 'KWD'].map((c) {
                            final active = _currency == c;
                            return ChoiceChip(
                              label: Text(c),
                              selected: active,
                              selectedColor: MizanColors.royalPrimary,
                              labelStyle: TextStyle(
                                color:
                                    active ? Colors.white : context.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                              onSelected: (_) => setState(() => _currency = c),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 16),
                        _inputRow(
                          context,
                          label: isAr ? 'الاسم المعروض' : 'Display Name',
                          hint: isAr ? 'مصطفى سلامة' : 'Your Name',
                          ctrl: _nameCtrl,
                          icon: Icons.person_outline_rounded,
                        ),
                        const SizedBox(height: 14),
                        _inputRow(
                          context,
                          label: isAr
                              ? 'الرصيد المتاح معك الآن (كاش / بنك)'
                              : 'Current Available Balance (Cash / Bank)',
                          hint: '0',
                          ctrl: _balanceCtrl,
                          icon: Icons.account_balance_wallet_outlined,
                          numeric: true,
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: 14),
                        _inputRow(
                          context,
                          label: isAr
                              ? 'متوسط الدخل / الراتب الشهري (اختياري)'
                              : 'Monthly Income / Salary (Optional)',
                          hint: '0',
                          ctrl: _salaryCtrl,
                          icon: Icons.payments_outlined,
                          numeric: true,
                        ),
                        const SizedBox(height: 14),
                        _inputRow(
                          context,
                          label: isAr
                              ? 'مبلغ الادخار المستهدف شهرياً (يُجنّب تلقائياً)'
                              : 'Monthly Savings Target (Set aside safely)',
                          hint: '0',
                          ctrl: _savingsCtrl,
                          icon: Icons.savings_outlined,
                          numeric: true,
                          onChanged: (_) => setState(() {}),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton(
                    onPressed: () => _completeSetup(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: MizanColors.royalPrimary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                    child: Text(
                      isAr
                          ? 'ابدأ رحلة التوازن المالي الآن ✨'
                          : 'Start My Financial Balance Now ✨',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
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

  Widget _inputRow(
    BuildContext context, {
    required String label,
    required String hint,
    required TextEditingController ctrl,
    required IconData icon,
    bool numeric = false,
    ValueChanged<String>? onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: context.textPrimary,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: ctrl,
          onChanged: onChanged,
          keyboardType: numeric
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.text,
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(icon, color: MizanColors.royalPrimary, size: 20),
            filled: true,
            fillColor: context.chipColor,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ],
    );
  }
}

/// Biometric & 4-Digit Backup PIN Lock Screen (Screen 14).
class AppLockScreen extends StatefulWidget {
  final bool isAr;
  final String backupPin;
  final VoidCallback onUnlocked;

  const AppLockScreen({
    super.key,
    required this.isAr,
    required this.backupPin,
    required this.onUnlocked,
  });

  @override
  State<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends State<AppLockScreen> {
  String _typedPin = '';
  bool _wrongPin = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _triggerBiometric());
  }

  Future<void> _triggerBiometric() async {
    final ok = await BiometricAuthService.authenticate(widget.isAr);
    if (ok && mounted) {
      widget.onUnlocked();
    }
  }

  void _tapDigit(String d) {
    if (_typedPin.length >= 4) return;
    final next = '$_typedPin$d';
    setState(() {
      _typedPin = next;
      _wrongPin = false;
    });
    if (next.length == 4) {
      if (widget.backupPin.isNotEmpty && next == widget.backupPin) {
        widget.onUnlocked();
      } else {
        Future<void>.delayed(const Duration(milliseconds: 220), () {
          if (mounted) {
            setState(() {
              _typedPin = '';
              _wrongPin = true;
            });
          }
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = widget.isAr;
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              MizanColors.royalDarkest,
              MizanColors.royalNavy,
              MizanColors.royalPrimary,
            ],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
            child: Column(
              children: [
                const SizedBox(height: 16),
                const MizanLogo(size: 66),
                const SizedBox(height: 16),
                Text(
                  isAr ? 'ميزان AI مقفل للأمان' : 'Mizan AI Locked',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _wrongPin
                      ? (isAr ? 'رمز PIN غير صحيح، حاول مرة أخرى' : 'Incorrect PIN, try again')
                      : (isAr
                          ? 'استخدم البصمة أو أدخل رمز الـ PIN المكون من 4 أرقام'
                          : 'Use fingerprint or enter your 4-digit backup PIN'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _wrongPin
                        ? const Color(0xFFFCA5A5)
                        : Colors.white.withValues(alpha: 0.80),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 22),

                // 4 PIN Dots
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(4, (i) {
                    final filled = i < _typedPin.length;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      width: 15,
                      height: 15,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: filled
                            ? MizanColors.emeraldBright
                            : Colors.white.withValues(alpha: 0.22),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.5),
                        ),
                      ),
                    );
                  }),
                ),
                const Spacer(),

                // 3x4 Keypad
                if (widget.backupPin.isNotEmpty)
                  Column(
                    children: [
                      for (final row in const [
                        ['1', '2', '3'],
                        ['4', '5', '6'],
                        ['7', '8', '9'],
                      ])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: row
                                .map((d) => _pinKey(d, () => _tapDigit(d)))
                                .toList(),
                          ),
                        ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _pinIconKey(
                            Icons.fingerprint_rounded,
                            _triggerBiometric,
                          ),
                          _pinKey('0', () => _tapDigit('0')),
                          _pinIconKey(
                            Icons.backspace_outlined,
                            () {
                              if (_typedPin.isNotEmpty) {
                                setState(() {
                                  _typedPin = _typedPin.substring(
                                    0,
                                    _typedPin.length - 1,
                                  );
                                });
                              }
                            },
                          ),
                        ],
                      ),
                    ],
                  )
                else
                  ElevatedButton.icon(
                    onPressed: _triggerBiometric,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: MizanColors.royalNavy,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 28,
                        vertical: 15,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                    icon: const Icon(Icons.fingerprint_rounded, size: 24),
                    label: Text(
                      isAr ? 'فتح بالبصمة الآن' : 'Unlock with Biometrics',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pinKey(String digit, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 68,
        height: 68,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
        ),
        alignment: Alignment.center,
        child: Text(
          digit,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 23,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _pinIconKey(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 68,
        height: 68,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.08),
        ),
        alignment: Alignment.center,
        child: Icon(icon, color: Colors.white, size: 26),
      ),
    );
  }
}
