import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/theme/mizan_theme.dart';
import '../widgets/mizan_badges.dart';
import '../widgets/mizan_logo.dart';

class LoginScreen extends StatefulWidget {
  final VoidCallback onSuccess;
  final bool allowSignups;
  const LoginScreen({super.key, required this.onSuccess, this.allowSignups = true});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  bool _isSignUp = false;
  bool _busy = false;
  bool _isAr = true;
  bool _obscure = true;
  String? _error;

  Future<void> _submit() async {
    if (_isSignUp && !widget.allowSignups) {
      setState(() => _error = _isAr
          ? 'التسجيل الجديد مغلق مؤقتاً من الإدارة.'
          : 'New signups are currently paused.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final auth = Supabase.instance.client.auth;
      if (_isSignUp) {
        await auth.signUp(
          email: _emailCtrl.text.trim(),
          password: _passCtrl.text.trim(),
          data: {'full_name': _nameCtrl.text.trim()},
        );
      } else {
        await auth.signInWithPassword(
          email: _emailCtrl.text.trim(),
          password: _passCtrl.text.trim(),
        );
      }
      widget.onSuccess();
    } catch (_) {
      setState(() => _error = _isAr
          ? 'تعذر تسجيل الدخول. راجع البريد وكلمة المرور وحاول مرة أخرى.'
          : 'Sign in failed. Please check your email and password.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = MizanColors.muted(context);

    return Directionality(
      textDirection: _isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: Stack(
          children: [
            // Top Royal-Blue Atmospheric Gradient
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 300,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      MizanColors.royalBlueDark,
                      MizanColors.royalBlue,
                      isDark ? MizanColors.charcoal : MizanColors.lightBg,
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        MizanLogo(height: 32, isDark: true, isAr: _isAr),
                        TextButton(
                          onPressed: () => setState(() => _isAr = !_isAr),
                          style: TextButton.styleFrom(
                            backgroundColor: Colors.white.withOpacity(0.18),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(color: Colors.white.withOpacity(0.3)),
                            ),
                          ),
                          child: Text(
                            _isAr ? 'English' : 'العربية',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Expanded(
                      child: Center(
                        child: SingleChildScrollView(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 420),
                            child: mizanCard(
                              context,
                              radius: 28,
                              padding: const EdgeInsets.all(22),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    _isSignUp
                                        ? (_isAr ? 'نبدأ على وضوح.' : 'Start with clarity.')
                                        : (_isAr ? 'أهلاً برجوعك.' : 'Welcome back.'),
                                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    _isSignUp
                                        ? (_isAr
                                            ? 'اعمل حسابك وخلّي أموالك في صورة واحدة متوازنة.'
                                            : 'Create your account and see your money in clear balance.')
                                        : (_isAr
                                            ? 'خطوة بسيطة، وصورتك المالية تبقى أوضح.'
                                            : 'One calm step to see your finances clearly.'),
                                    style: TextStyle(fontSize: 12.5, color: muted),
                                  ),
                                  const SizedBox(height: 20),
                                  if (widget.allowSignups) ...[
                                    Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: BoxDecoration(
                                        color: isDark ? MizanColors.charcoal : MizanColors.lightBg,
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Row(
                                        children: [
                                          _segTab(
                                            _isAr ? 'دخول' : 'Sign in',
                                            !_isSignUp,
                                            () => setState(() => _isSignUp = false),
                                          ),
                                          _segTab(
                                            _isAr ? 'حساب جديد' : 'Create account',
                                            _isSignUp,
                                            () => setState(() => _isSignUp = true),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 18),
                                  ],
                                  if (_isSignUp) ...[
                                    _label(_isAr ? 'الاسم الكامل' : 'Full name', muted),
                                    const SizedBox(height: 6),
                                    TextField(
                                      controller: _nameCtrl,
                                      decoration: InputDecoration(
                                        hintText: _isAr ? 'عمر أحمد' : 'Omar Ahmed',
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                  ],
                                  _label(_isAr ? 'البريد الإلكتروني' : 'Email', muted),
                                  const SizedBox(height: 6),
                                  TextField(
                                    controller: _emailCtrl,
                                    keyboardType: TextInputType.emailAddress,
                                    decoration: const InputDecoration(hintText: 'omar@example.com'),
                                  ),
                                  const SizedBox(height: 14),
                                  _label(_isAr ? 'كلمة المرور' : 'Password', muted),
                                  const SizedBox(height: 6),
                                  TextField(
                                    controller: _passCtrl,
                                    obscureText: _obscure,
                                    decoration: InputDecoration(
                                      hintText: '••••••••',
                                      suffixIcon: IconButton(
                                        icon: Icon(
                                          _obscure
                                              ? Icons.visibility_outlined
                                              : Icons.visibility_off_outlined,
                                          size: 19,
                                        ),
                                        onPressed: () => setState(() => _obscure = !_obscure),
                                      ),
                                    ),
                                  ),
                                  if (_error != null) ...[
                                    const SizedBox(height: 14),
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: MizanColors.danger.withOpacity(0.12),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: MizanColors.danger.withOpacity(0.4),
                                        ),
                                      ),
                                      child: Text(
                                        _error!,
                                        style: const TextStyle(
                                          color: MizanColors.danger,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 20),
                                  SizedBox(
                                    height: 52,
                                    child: ElevatedButton(
                                      onPressed: _busy ? null : _submit,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: MizanColors.royalBlue,
                                        foregroundColor: Colors.white,
                                        elevation: 3,
                                        shadowColor: MizanColors.royalBlue.withOpacity(0.35),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(18),
                                        ),
                                      ),
                                      child: _busy
                                          ? const SizedBox(
                                              width: 20,
                                              height: 20,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: Colors.white,
                                              ),
                                            )
                                          : Text(
                                              _isSignUp
                                                  ? (_isAr ? 'إنشاء حساب' : 'Create account')
                                                  : (_isAr ? 'دخول لحسابك' : 'Sign in'),
                                              style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(
                                        Icons.verified_user_outlined,
                                        size: 15,
                                        color: MizanColors.emerald,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        _isAr
                                            ? 'بياناتك مشفرة وتحت سيطرتك'
                                            : 'Your data stays encrypted & under your control',
                                        style: TextStyle(fontSize: 11, color: muted),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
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
      ),
    );
  }

  Widget _label(String t, Color muted) =>
      Text(t, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: muted));

  Widget _segTab(String label, bool active, VoidCallback onTap) => Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(
              color: active ? MizanColors.royalBlue : Colors.transparent,
              borderRadius: BorderRadius.circular(13),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: active ? Colors.white : MizanColors.muted(context),
              ),
            ),
          ),
        ),
      );
}
