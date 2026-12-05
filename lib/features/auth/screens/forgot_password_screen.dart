import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:garbigo_frontend/core/ui/toaster.dart';
import 'package:garbigo_frontend/features/auth/providers/auth_provider.dart';
import 'package:garbigo_frontend/features/auth/screens/auth_shell.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(authProvider.notifier).clearError();
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final sent = await ref.read(authProvider.notifier).forgotPassword(_emailController.text.trim());
    if (!mounted || !sent) return;
    Toaster.success('Reset link sent. Check your inbox.');
    context.go('/signin?notice=reset-sent');
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    return AuthShell(
      heading: 'Locked out? It happens.',
      blurb:
          'Tell us the email you signed up with and we will send a link that lets you choose a new password.',
      title: 'Reset password',
      subtitle: 'We will email you a reset link.',
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                labelText: 'Email',
                prefixIcon: Icon(Icons.mail_outline),
              ),
              validator: (v) =>
                  (v != null && v.contains('@')) ? null : 'That email does not look right',
            ),
            const SizedBox(height: 20),
            AuthSubmit(
              label: 'Send reset link',
              loading: authState.isLoading,
              onPressed: _submit,
            ),
            if (authState.error != null) ...[
              const SizedBox(height: 14),
              AuthNotice(message: authState.error!),
            ],
            const SizedBox(height: 14),
            AuthFooterLink(
              lead: 'Remembered it?',
              action: 'Back to sign in',
              onTap: () => context.go('/signin'),
            ),
          ],
        ),
      ),
    );
  }
}
