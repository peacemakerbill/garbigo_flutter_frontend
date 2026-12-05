import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:garbigo_frontend/core/ui/toaster.dart';
import 'package:garbigo_frontend/features/auth/providers/auth_provider.dart';
import 'package:garbigo_frontend/features/auth/screens/auth_shell.dart';

class ResendVerificationScreen extends ConsumerStatefulWidget {
  const ResendVerificationScreen({super.key});

  @override
  ConsumerState<ResendVerificationScreen> createState() =>
      _ResendVerificationScreenState();
}

class _ResendVerificationScreenState
    extends ConsumerState<ResendVerificationScreen> {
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
    final sent = await ref.read(authProvider.notifier).resendVerification(_emailController.text.trim());
    if (!mounted || !sent) return;
    Toaster.success('Verification link sent. Check your inbox.');
    context.go('/signin?notice=verification-sent');
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    return AuthShell(
      heading: 'One more step to get you in.',
      blurb:
          'If the first email never arrived or the link expired, ask for a fresh one here. Check the spam folder too.',
      title: 'Resend verification',
      subtitle: 'Enter the address you registered with.',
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
                labelText: 'Email address',
                prefixIcon: Icon(Icons.mail_outline),
              ),
              validator: (v) => (v != null && v.contains('@'))
                  ? null
                  : 'Please enter a valid email',
            ),
            const SizedBox(height: 20),
            AuthSubmit(
              label: 'Send a new link',
              loading: authState.isLoading,
              onPressed: _submit,
            ),
            if (authState.error != null) ...[
              const SizedBox(height: 14),
              AuthNotice(message: authState.error!),
            ],
            const SizedBox(height: 14),
            AuthFooterLink(
              lead: 'Already verified?',
              action: 'Back to sign in',
              onTap: () => context.go('/signin'),
            ),
          ],
        ),
      ),
    );
  }
}
