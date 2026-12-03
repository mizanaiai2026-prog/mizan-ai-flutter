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
      setState(() => _error = 'تعذر تسجيل الدخول. راجع البريد وكلمة المرور وحاول تاني.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: MizanColors.charcoal,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: MizanLogo(height: 34, isDark: true, isAr: true)),
                    const SizedBox(height: 28),
                    Text(_isSignUp ? 'نبدأ على وضوح.' : 'أهلاً برجوعك.', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w600, color: Colors.white)),
                    const SizedBox(height: 6),
                    Text(_isSignUp ? 'اعمل حسابك وخلي أموالك في صورة واحدة.' : 'خطوة بسيطة، وصورتك المالية تبقى أوضح.', style: const TextStyle(fontSize: 13, color: MizanColors.mutedDark)),
                    const SizedBox(height: 22),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(color: MizanColors.darkSurface, borderRadius: BorderRadius.circular(16), border: Border.all(color: MizanColors.darkBorder)),
                      child: Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setState(() => _isSignUp = false),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(color: !_isSignUp ? MizanColors.charcoal : Colors.transparent, borderRadius: BorderRadius.circular(12)),
                                alignment: Alignment.center,
                                child: Text('دخول', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: !_isSignUp ? Colors.white : MizanColors.mutedDark)),
                              ),
                            ),
                          ),
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setState(() => _isSignUp = true),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(color: _isSignUp ? MizanColors.charcoal : Colors.transparent, borderRadius: BorderRadius.circular(12)),
                                alignment: Alignment.center,
                                child: Text('حساب جديد', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _isSignUp ? Colors.white : MizanColors.mutedDark)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (_isSignUp) ...[_field(_nameCtrl, 'الاسم الكامل', false), const SizedBox(height: 12)],
                    _field(_emailCtrl, 'البريد الإلكتروني', false),
                    const SizedBox(height: 12),
                    _field(_passCtrl, 'كلمة المرور', true),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: MizanColors.danger.withOpacity(0.12), borderRadius: BorderRadius.circular(14), border: Border.all(color: MizanColors.danger.withOpacity(0.35))),
                        child: Text(_error!, style: const TextStyle(color: Color(0xFFFCA5A5), fontSize: 12)),
                      ),
                    ],
                    const SizedBox(height: 20),
                    SizedBox(
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _busy ? null : _submit,
                        style: ElevatedButton.styleFrom(backgroundColor: MizanColors.emerald, foregroundColor: MizanColors.charcoal, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                        child: Text(_busy ? '...' : (_error != null ? 'المحاولة مرة أخرى' : (_isSignUp ? 'إنشاء حساب' : 'دخول لحسابك')), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(TextEditingController ctrl, String hint, bool obscure) => TextField(
    controller: ctrl,
    obscureText: obscure,
    style: const TextStyle(color: Colors.white, fontSize: 13),
    decoration: InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: MizanColors.mutedDark, fontSize: 12),
      filled: true,
      fillColor: MizanColors.darkSurface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: MizanColors.darkBorder)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: MizanColors.darkBorder)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: MizanColors.emerald)),
    ),
  );
}
