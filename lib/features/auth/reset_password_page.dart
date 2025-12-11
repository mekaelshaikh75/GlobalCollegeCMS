import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supa;
import '../../core/services/sb.dart';

class ResetPasswordPage extends StatefulWidget {
  const ResetPasswordPage({super.key});
  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final _newPass = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  String? _err;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _hydrateRecoverySession();
  }

  Future<void> _hydrateRecoverySession() async {
    try {
      await SB.I.auth.getSessionFromUrl(Uri.base);
    } catch (_) {
      // ignore—user might already be in a recovery session
    } finally {
      if (mounted) setState(() => _ready = true);
    }
  }

  Future<void> _update() async {
    setState(() { _busy = true; _err = null; });
    try {
      final p1 = _newPass.text;
      final p2 = _confirm.text;
      if (p1.isEmpty || p2.isEmpty) throw Exception('Enter password in both fields');
      if (p1 != p2) throw Exception('Passwords do not match');
      if (p1.length < 8) throw Exception('Password must be at least 8 characters');

      await SB.I.auth.updateUser(supa.UserAttributes(password: p1));

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password updated. Please log in.')),
      );
      context.go('/login');
    } catch (e) {
      setState(() => _err = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final txt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Reset Password')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Card(
            margin: const EdgeInsets.all(24),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Set a new password', style: txt.headlineMedium),
                  const SizedBox(height: 16),
                  if (!_ready)
                    const Center(child: Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(),
                    ))
                  else ...[
                    TextField(
                      controller: _newPass,
                      obscureText: _obscure,
                      decoration: InputDecoration(
                        labelText: 'New password',
                        prefixIcon: const Icon(Icons.lock),
                        suffixIcon: IconButton(
                          onPressed: () => setState(() => _obscure = !_obscure),
                          icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _confirm,
                      obscureText: _obscure,
                      decoration: const InputDecoration(
                        labelText: 'Confirm password',
                        prefixIcon: Icon(Icons.lock_outline),
                      ),
                    ),
                    if (_err != null) ...[
                      const SizedBox(height: 8),
                      Text(_err!, style: TextStyle(color: cs.error)),
                    ],
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 46,
                      child: FilledButton(
                        onPressed: _busy ? null : _update,
                        child: _busy
                            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Text('Update password'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
