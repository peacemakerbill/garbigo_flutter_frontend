import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:garbigo_frontend/core/constants/app_strings.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/core/widgets/garbigo_mark.dart';
import 'package:garbigo_frontend/core/widgets/glass_card.dart';
import 'package:garbigo_frontend/core/widgets/theme_picker.dart';
import 'package:garbigo_frontend/features/auth/providers/auth_provider.dart';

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
      final authNotifier = ref.read(authProvider.notifier);
      authNotifier.login(
        _emailController.text.trim(),
        _passwordController.text,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLargeScreen = MediaQuery.of(context).size.width > 820;

    ref.listen<AuthState>(authProvider, (previous, next) {
      if (next.token != null && previous?.token == null && !next.isLoading) {
        Helpers.showToast('Logged in successfully');
      }
    });

    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: isLargeScreen
                      ? _buildWideLayout(context)
                      : _buildMobileLayout(context),
                ),
              ),
            ),
            const Positioned(
              top: 12,
              right: 16,
              child: ThemePickerButton(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWideLayout(BuildContext context) {
    final p = context.palette;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1020),
      child: Reveal(
        child: GlassCard(
          padding: EdgeInsets.zero,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 5,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: p.brandGradient,
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(p.radius * 1.4),
                        bottomLeft: Radius.circular(p.radius * 1.4),
                      ),
                    ),
                    padding: const EdgeInsets.all(44),
                    child: _buildHero(context),
                  ),
                ),
                Expanded(
                  flex: 6,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 44,
                      vertical: 36,
                    ),
                    child: _buildFormCard(context),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHero(BuildContext context) {
    final p = context.palette;
    final on = p.onPrimary;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: tint(Colors.white, 0.92),
            borderRadius: BorderRadius.circular(p.radius * 1.2),
          ),
          child: const GarbigoMark(size: 74),
        ),
        const SizedBox(height: 28),
        Reveal(
          delay: const Duration(milliseconds: 150),
          child: Text(
            'Welcome to ${AppStrings.appName}',
            style: TextStyle(
              color: on,
              fontSize: 30,
              fontWeight: FontWeight.w800,
              height: 1.2,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Reveal(
          delay: const Duration(milliseconds: 280),
          child: Text(
            'Sign in to manage your waste collection services, track pickups and keep your city cleaner.',
            style: TextStyle(color: tint(on, 0.85), fontSize: 15.5, height: 1.5),
          ),
        ),
        const SizedBox(height: 28),
        Reveal(
          delay: const Duration(milliseconds: 420),
          child: _HeroPoint(icon: Icons.local_shipping_outlined, label: 'Live pickup tracking', color: on),
        ),
        const SizedBox(height: 12),
        Reveal(
          delay: const Duration(milliseconds: 520),
          child: _HeroPoint(icon: Icons.account_balance_wallet_outlined, label: 'Wallet and payments in one place', color: on),
        ),
        const SizedBox(height: 12),
        Reveal(
          delay: const Duration(milliseconds: 620),
          child: _HeroPoint(icon: Icons.groups_outlined, label: 'A community that recycles together', color: on),
        ),
      ],
    );
  }

  Widget _buildMobileLayout(BuildContext context) {
    final p = context.palette;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: Reveal(
        child: GlassCard(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
          child: Column(
            children: [
              const GarbigoMark(size: 84),
              const SizedBox(height: 12),
              Text(
                AppStrings.appName,
                style: TextStyle(
                  fontSize: 28,
                  color: p.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text('Sign in to continue', style: TextStyle(color: p.textMuted)),
              const SizedBox(height: 26),
              _buildFormCard(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFormCard(BuildContext context) {
    final authState = ref.watch(authProvider);
    final p = context.palette;

    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Sign in',
            style: TextStyle(
              color: p.textStrong,
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Use the email you registered with.',
            style: TextStyle(color: p.textMuted),
          ),
          const SizedBox(height: 22),
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Email',
              hintText: 'Enter your email address',
              prefixIcon: Icon(Icons.email_outlined),
            ),
            validator: (value) {
              if (value == null || value.isEmpty) return 'Please enter email';
              if (!value.contains('@')) return 'Invalid email';
              return null;
            },
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _passwordController,
            obscureText: _obscurePassword,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _submitForm(),
            decoration: InputDecoration(
              labelText: 'Password',
              hintText: 'Enter your password',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscurePassword ? Icons.visibility : Icons.visibility_off,
                ),
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
            validator: (value) {
              if (value == null || value.isEmpty) return 'Please enter password';
              if (value.length < 6) return 'Password too short';
              return null;
            },
          ),
          const SizedBox(height: 6),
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
          const SizedBox(height: 12),
          SizedBox(
            height: 52,
            child: authState.isLoading
                ? Center(
                    child: SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        color: p.primary,
                      ),
                    ),
                  )
                : ElevatedButton(
                    onPressed: _submitForm,
                    child: const Text(AppStrings.signin),
                  ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            child: authState.error == null
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: tint(p.danger, 0.12),
                        borderRadius: BorderRadius.circular(p.radius * 0.6),
                        border: Border.all(color: tint(p.danger, 0.5)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.error_outline, color: p.danger, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              authState.error!,
                              style: TextStyle(color: p.danger),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: () => context.go('/signup'),
            child: const Text("Don't have an account? Sign Up"),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: Divider(color: p.outline)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  'Or continue with',
                  style: TextStyle(color: p.textMuted, fontSize: 13),
                ),
              ),
              Expanded(child: Divider(color: p.outline)),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _SocialButton(
                icon: Icons.g_mobiledata,
                label: 'Google',
                color: const Color(0xFFDB4437),
                onTap: ref.read(authProvider.notifier).googleLogin,
              ),
              const SizedBox(width: 14),
              _SocialButton(
                icon: Icons.facebook,
                label: 'Facebook',
                color: const Color(0xFF1877F2),
                onTap: ref.read(authProvider.notifier).facebookLogin,
              ),
              const SizedBox(width: 14),
              _SocialButton(
                icon: Icons.apple,
                label: 'Apple',
                color: p.isDark ? Colors.white : Colors.black,
                onTap: ref.read(authProvider.notifier).appleLogin,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroPoint extends StatelessWidget {
  const _HeroPoint({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: tint(color, 0.18),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w600,
              fontSize: 14.5,
            ),
          ),
        ),
      ],
    );
  }
}

class _SocialButton extends StatelessWidget {
  const _SocialButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Tooltip(
      message: 'Continue with $label',
      child: InkWell(
        borderRadius: BorderRadius.circular(p.radius * 0.75),
        onTap: onTap,
        child: Container(
          width: 64,
          height: 52,
          decoration: BoxDecoration(
            color: tint(p.isDark ? p.surfaceAlt : p.surface, 0.85),
            borderRadius: BorderRadius.circular(p.radius * 0.75),
            border: Border.all(color: p.outline),
          ),
          child: Icon(icon, color: color, size: 30),
        ),
      ),
    );
  }
}
