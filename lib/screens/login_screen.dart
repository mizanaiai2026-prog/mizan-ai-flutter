import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/theme/mizan_theme.dart';
import '../widgets/mizan_logo.dart';

class LoginScreen extends StatefulWidget {
  final VoidCallback onSuccess;
  const LoginScreen({super.key, required this.onSuccess});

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
  String? _error;

  Future<void> _submit() async {
    setState(() { _busy = true; _error = null; });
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
          ? 'تعذر تسجيل الدخول. راجع البريد وكلمة المرور وحاول تاني.'
          : 'Sign in failed. Please check your email and password.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: _isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: MizanColors.charcoal,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Column(
              children: [
                // Top Row: Logo & Language Toggle
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    MizanLogo(height: 28, isDark: true, isAr: _isAr),
                    TextButton(
                      onPressed: () => setState(() => _isAr = !_isAr),
                      style: TextButton.styleFrom(
                        backgroundColor: MizanColors.darkSurface,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: const BorderSide(color: MizanColors.darkBorder),
                        ),
                      ),
                      child: Text(_isAr ? 'EN' : 'ع', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 400),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              _isSignUp
                                  ? (_isAr ? 'نبدأ على وضوح.' : 'Start with clarity.')
                                  : (_isAr ? 'أهلًا برجوعك.' : 'Welcome back.'),
                              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: Colors.white),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _isSignUp
                                  ? (_isAr ? 'اعمل حسابك وخلّي أموالك في صورة واحدة.' : 'Create your account and keep your money in one clear view.')
                                  : (_isAr ? 'خطوة بسيطة، وصورتك المالية تبقى أوضح.' : 'One calm step to see your finances clearly.'),
                              style: const TextStyle(fontSize: 13, color: MizanColors.mutedDark),
                            ),
                            const SizedBox(height: 24),

                            // Figma Segmented Control
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: MizanColors.darkSurface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: MizanColors.darkBorder),
                              ),
                              child: Row(
                                children: [
                                  _segTab(_isAr ? 'دخول' : 'Sign in', !_isSignUp, () => setState(() => _isSignUp = false)),
                                  _segTab(_isAr ? 'حساب جديد' : 'Create account', _isSignUp, () => setState(() => _isSignUp = true)),
                                ],
                              ),
                            ),
                            const SizedBox(height: 20),

                            if (_isSignUp) ...[
                              _label(_isAr ? 'الاسم الكامل' : 'Full name'),
                              const SizedBox(height: 6),
                              TextField(controller: _nameCtrl, decoration: InputDecoration(hintText: _isAr ? 'عمر أحمد' : 'Omar Ahmed')),
                              const SizedBox(height: 14),
                            ],
                            _label(_isAr ? 'البريد الإلكتروني' : 'Email'),
                            const SizedBox(height: 6),
                            TextField(controller: _emailCtrl, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(hintText: 'omar@example.com')),
                            const SizedBox(height: 14),
                            _label(_isAr ? 'كلمة المرور' : 'Password'),
                            const SizedBox(height: 6),
                            TextField(controller: _passCtrl, obscureText: true, decoration: const InputDecoration(hintText: '••••••••••')),
                            if (_error != null) ...[
                              const SizedBox(height: 14),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: MizanColors.danger.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: MizanColors.danger.withOpacity(0.4)),
                                ),
                                child: Text(_error!, style: const TextStyle(color: Color(0xFFFCA5A5), fontSize: 12)),
                              ),
                            ],
                            const SizedBox(height: 22),
                            SizedBox(
                              height: 52,
                              child: ElevatedButton(
                                onPressed: _busy ? null : _submit,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: MizanColors.emerald,
                                  foregroundColor: MizanColors.charcoal,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                ),
                                child: _busy
                                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: MizanColors.charcoal))
                                    : Text(
                                        _isSignUp
                                            ? (_isAr ? 'إنشاء حساب' : 'Create account')
                                            : (_isAr ? 'دخول لحسابك' : 'Sign in to account'),
                                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                                      ),
                              ),
                            ),
                            const SizedBox(height: 20),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.shield_outlined, size: 14, color: MizanColors.mutedDark),
                                const SizedBox(width: 6),
                                Text(_isAr ? 'بياناتك تحت سيطرتك' : 'Your data stays under your control', style: const TextStyle(fontSize: 11, color: MizanColors.mutedDark)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(String t) => Text(t, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: MizanColors.mutedDark));

  Widget _segTab(String label, bool active, VoidCallback onTap) => Expanded(
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: active ? MizanColors.charcoal : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.center,
        child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: active ? Colors.white : MizanColors.mutedDark)),
      ),
    ),
  );
}
