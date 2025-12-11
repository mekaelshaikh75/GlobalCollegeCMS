import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/services/sb.dart';

class AdminLoginPage extends StatefulWidget {
  const AdminLoginPage({super.key});
  @override
  State<AdminLoginPage> createState() => _AdminLoginPageState();
}

class _AdminLoginPageState extends State<AdminLoginPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _busy = false;
  bool _obscure = true;
  bool _remember = false;
  String? _err;

  Future<void> _showSnack(String msg) async {
    if (!mounted) return;
    final sm = ScaffoldMessenger.of(context);
    sm.clearSnackBars();
    final c = sm.showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      content: Text(msg),
      duration: const Duration(seconds: 2),
    ));
    await c.closed;
  }

  Future<void> _signIn() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() { _busy = true; _err = null; });
    try {
      await SB.I.auth.signInWithPassword(
        email: _email.text.trim(),
        password: _password.text,
      );
      await _showSnack('Login successful');
      if (!mounted) return;
      context.go('/');
    } catch (e) {
      setState(() => _err = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendResetEmail() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      await _showSnack('Enter your email first.');
      return;
    }
    try {
      final redirect = '${Uri.base.origin}/auth-callback';
      await SB.I.auth.resetPasswordForEmail(email, redirectTo: redirect);
      await _showSnack('Reset link sent to $email');
    } catch (e) {
      await _showSnack('Reset failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final txt = Theme.of(context).textTheme;
    final isWide = MediaQuery.of(context).size.width >= 900;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: isWide ? 980 : 640),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 32),
            child: Row(
              children: [
                if (isWide) ...[
                  Expanded(child: _BrandPanel()),
                  const SizedBox(width: 24),
                ],
                Expanded(
                  child: Card(
                    elevation: 0,
                    color: Colors.white,
                    surfaceTintColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(color: cs.outlineVariant),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 22),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text('Welcome Back', style: txt.headlineMedium),
                            const SizedBox(height: 4),
                            Text('Sign in to your administrator account',
                                style: txt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                            const SizedBox(height: 24),

                            Text('Email', style: txt.titleMedium),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _email,
                              keyboardType: TextInputType.emailAddress,
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) return 'Please enter your email';
                                final ok = RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(v.trim());
                                if (!ok) return 'Enter a valid email';
                                return null;
                              },
                              decoration: const InputDecoration(
                                hintText: 'admin@yourcampus.edu',
                                prefixIcon: Icon(Icons.mail_outline),
                              ),
                            ),

                            const SizedBox(height: 16),

                            Text('Password', style: txt.titleMedium),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _password,
                              obscureText: _obscure,
                              validator: (v) => (v == null || v.isEmpty) ? 'Please enter your password' : null,
                              onFieldSubmitted: (_) => _signIn(),
                              decoration: InputDecoration(
                                hintText: '••••••••',
                                prefixIcon: const Icon(Icons.lock_outline),
                                suffixIcon: IconButton(
                                  tooltip: _obscure ? 'Show' : 'Hide',
                                  onPressed: () => setState(() => _obscure = !_obscure),
                                  icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
                                ),
                              ),
                            ),

                            const SizedBox(height: 10),

                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              runSpacing: 8,
                              spacing: 12,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Checkbox(
                                      value: _remember,
                                      onChanged: (v) => setState(() => _remember = v ?? false),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                                    ),
                                    Text('Remember me on this computer', style: txt.bodyMedium),
                                  ],
                                ),
                                TextButton(
                                  onPressed: _sendResetEmail,
                                  child: Text('Forgot Password', style: txt.titleMedium),
                                ),
                              ],
                            ),

                            if (_err != null) ...[
                              const SizedBox(height: 6),
                              Text(_err!, style: TextStyle(color: cs.error)),
                            ],

                            const SizedBox(height: 16),

                            SizedBox(
                              height: 48,
                              child: FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF1D2A6C),
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                onPressed: _busy ? null : _signIn,
                                child: _busy
                                    ? const SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(strokeWidth: 2),
                                      )
                                    : const Text('Log in'),
                              ),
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
}

class _BrandPanel extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final txt = Theme.of(context).textTheme;
    return Container(
      height: 520,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [cs.primary.withOpacity(0.06), cs.primary.withOpacity(0.02)],
        ),
        boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 24, offset: Offset(0, 10))],
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 240, maxHeight: 120),
              child: Image.asset(
                'assets/brand/global_college_logo.png',
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => Icon(Icons.school_rounded, size: 72, color: cs.primary),
              ),
            ),
            const SizedBox(height: 16),
            Text('Global College', style: txt.titleMedium?.copyWith(fontSize: 22, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text('Administrator Console', style: txt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
          ]),
        ),
      ),
    );
  }
}
