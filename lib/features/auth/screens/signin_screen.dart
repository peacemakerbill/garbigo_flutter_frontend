import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:garbigo_frontend/core/constants/app_strings.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/features/auth/providers/auth_provider.dart';
import 'package:garbigo_frontend/features/auth/screens/auth_shell.dart';

class SigninScreen extends ConsumerStatefulWidget {
  const SigninScreen({super.key});

  @override
  ConsumerState<SigninScreen> createState() => _SigninScreenState();
}

class _SigninScreenState extends ConsumerState<SigninScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submitForm() {
    if (_formKey.currentState!.validate()) {
      ref.read(authProvider.notifier).login(
            _emailController.text.trim(),
            _passwordController.text,
          );
    }
  }

  /// The calm message shown above the form after another screen sent the person here.
  String? _noticeFor(String? key) {
    switch (key) {
      case 'reset-sent':
        return 'We sent a password reset link to your email. Open it, choose a new password, then sign in here. '
            'If it does not arrive in a few minutes, check your spam folder.';
      case 'verification-sent':
        return 'We sent a new verification link to your email. Open it, then sign in here.';
      case 'password-changed':
        return 'Your password was changed. Sign in with the new one.';
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AuthState>(authProvider, (previous, next) {
      if (next.token != null && previous?.token == null && !next.isLoading) {
        Helpers.showToast('Logged in successfully');
      }
    });
    final authState = ref.watch(authProvider);
    final notice = _noticeFor(GoRouterState.of(context).uri.queryParameters['notice']);

    return AuthShell(
      heading: 'Pickups, payments and your neighbourhood in one place.',
      blurb:
          'Schedule a collection, follow the truck on the map and pay from your wallet. Collectors, finance and support '
          'sign in here too.',
      title: 'Sign in',
      subtitle: 'Use the email you registered with.',
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (notice != null) ...[
              AuthNotice(message: notice, good: true),
              const SizedBox(height: 14),
            ],
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(
                labelText: 'Email',
                prefixIcon: Icon(Icons.mail_outline),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) return 'Please enter your email';
                if (!value.contains('@')) return 'That email does not look right';
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              onFieldSubmitted: (_) => _submitForm(),
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) return 'Please enter your password';
                if (value.length < 6) return 'Password is too short';
                return null;
              },
            ),
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: () => context.go('/forgot'),
                  child: const Text(AppStrings.forgotPassword),
                ),
                TextButton(
                  onPressed: () => context.go('/resend-verification'),
                  child: const Text('Resend verification email'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            AuthSubmit(
              label: AppStrings.signin,
              loading: authState.isLoading,
              onPressed: _submitForm,
            ),
            if (authState.error != null) ...[
              const SizedBox(height: 14),
              AuthNotice(message: authState.error!),
            ],
            const SizedBox(height: 20),
            const AuthDivider(label: 'or continue with'),
            const SizedBox(height: 16),
            SocialSignInGrid(enabled: !authState.isLoading),
            const SizedBox(height: 10),
            AuthFooterLink(
              lead: 'New to Garbigo?',
              action: 'Create an account',
              onTap: () => context.go('/signup'),
            ),
          ],
        ),
      ),
    );
  }
}
