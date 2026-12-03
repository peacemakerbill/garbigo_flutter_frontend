import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/features/auth/providers/auth_provider.dart';
import 'package:garbigo_frontend/features/auth/screens/auth_shell.dart';

class VerifyEmailScreen extends ConsumerStatefulWidget {
  final String token;

  const VerifyEmailScreen({super.key, required this.token});

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  bool _hasAttemptedVerification = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _verifyEmail();
    });
  }

  Future<void> _verifyEmail() async {
    if (_hasAttemptedVerification || widget.token.isEmpty || !mounted) return;
    setState(() => _hasAttemptedVerification = true);
    await ref.read(authProvider.notifier).verifyEmail(widget.token);
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);

    // Go to sign in a moment after the address is confirmed.
    ref.listen<AuthState>(authProvider, (previous, next) {
      final done = next.verified && !next.isLoading && next.error == null;
      final wasDone = (previous?.verified ?? false) &&
          !(previous?.isLoading ?? false) &&
          previous?.error == null;
      if (done && !wasDone) {
        Future<void>.delayed(const Duration(milliseconds: 1400), () {
          if (context.mounted) context.go('/signin');
        });
      }
    });

    final isError = authState.error != null;
    return AuthShell(
      heading: isError ? 'That link did not work.' : 'Checking your email address.',
      blurb: isError
          ? 'The link may have expired or been used already. You can ask for a new one.'
          : 'This only takes a moment. You will be sent to sign in as soon as it is done.',
      title: isError ? 'Verification failed' : 'Email verification',
      subtitle: isError
          ? 'Something went wrong while confirming the address.'
          : 'Hold on while we confirm it.',
      child: _content(context, authState),
    );
  }

  Widget _content(BuildContext context, AuthState authState) {
    final p = context.palette;
    if (widget.token.isEmpty && !authState.verified) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AuthNotice(
            message: 'This link has no verification code in it. Open it again from the email, or ask for a new one.',
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () => context.go('/resend-verification'),
            child: const Text('Send me a new link'),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: () => context.go('/signin'),
            child: const Text('Back to sign in'),
          ),
        ],
      );
    }
    if (authState.isLoading || (!_hasAttemptedVerification && authState.error == null && !authState.verified)) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: SizedBox(
            width: 34,
            height: 34,
            child: CircularProgressIndicator(strokeWidth: 3, color: p.primary),
          ),
        ),
      );
    }
    if (authState.error != null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthNotice(message: authState.error!),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () => context.go('/resend-verification'),
            child: const Text('Send me a new link'),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: () => context.go('/signin'),
            child: const Text('Back to sign in'),
          ),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AuthNotice(
          message: 'Your email is verified and the account is active.',
          good: true,
        ),
        const SizedBox(height: 20),
        ElevatedButton(
          onPressed: () => context.go('/signin'),
          child: const Text('Go to sign in'),
        ),
      ],
    );
  }
}
