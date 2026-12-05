import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/widgets/brand_badge.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/constants/app_strings.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/widgets/garbigo_mark.dart';
import 'package:garbigo_frontend/core/widgets/panel.dart';
import 'package:garbigo_frontend/core/widgets/realistic_scene.dart';
import 'package:garbigo_frontend/core/widgets/social_logos.dart';
import 'package:garbigo_frontend/core/widgets/theme_picker.dart';
import 'package:garbigo_frontend/features/auth/widgets/browser_sign_in.dart';

/// The frame shared by every account screen. A full screen, animated street scene fills the background. On wide
/// screens the form sits in a split card with the scene showing through on the left, on narrow screens the scene shows
/// above the form. It scrolls, so nothing here can overflow however small the window is.
class AuthShell extends StatelessWidget {
  const AuthShell({
    super.key,
    required this.heading,
    required this.blurb,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  /// Large line on the scene side.
  final String heading;
  final String blurb;

  /// Header of the form.
  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width >= 900;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          RealisticScene(brand: context.palette.primary),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, box) {
                final pad = wide ? 28.0 : 14.0;
                return SingleChildScrollView(
                  padding: EdgeInsets.all(pad),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (box.maxHeight - pad * 2).clamp(0.0, 4000.0).toDouble(),
                    ),
                    child: Center(
                      child: wide ? _wide(context, box.maxHeight - pad * 2) : _narrow(context),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  TextStyle _display(BuildContext context, double size, Color color) {
    final p = context.palette;
    return TextStyle(
      fontFamily: p.displayFont,
      fontWeight: FontWeight.w700,
      fontSize: size,
      color: color,
      height: 1.15,
      letterSpacing: -0.4,
    );
  }

  Widget _wide(BuildContext context, double available) {
    final p = context.palette;
    final height = available.clamp(580.0, 740.0).toDouble();
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1080),
      child: Reveal(
        child: Container(
          height: height,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(p.radius),
            border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
            boxShadow: const [
              BoxShadow(color: Color(0x66000000), blurRadius: 40, offset: Offset(0, 18)),
            ],
          ),
          child: Stack(
            children: [
              Row(
                children: [
                  Expanded(flex: 5, child: _sceneSide(context)),
                  Expanded(flex: 6, child: ColoredBox(color: p.surface, child: _formSide(context))),
                ],
              ),
              const Positioned(top: 12, right: 12, child: BrandBadge(size: 30)),
            ],
          ),
        ),
      ),
    );
  }

  /// The left half of the wide card. The street shows through, with a soft dark fade behind the words so they stay
  /// readable at every time of day.
  Widget _sceneSide(BuildContext context) {
    const ink = Colors.white;
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xA6000000), Color(0x66000000), Color(0x00000000)],
          stops: [0, 0.38, 0.72],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(40, 38, 40, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const GarbigoMark(size: 42),
                const SizedBox(width: 12),
                Text(AppStrings.appName, style: _display(context, 22, ink)),
              ],
            ),
            const SizedBox(height: 34),
            Text(heading, style: _display(context, 30, ink)),
            const SizedBox(height: 12),
            Text(
              blurb,
              style: const TextStyle(
                color: Color(0xE6FFFFFF),
                fontSize: 15,
                height: 1.5,
                shadows: [Shadow(color: Color(0x80000000), blurRadius: 8)],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _formSide(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 44, vertical: 30),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: (box.maxHeight - 60).clamp(0.0, 4000.0).toDouble()),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: _formBody(context, withThemeButton: true),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _narrow(BuildContext context) {
    final p = context.palette;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: Reveal(
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(p.radius),
            border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
            boxShadow: const [
              BoxShadow(color: Color(0x66000000), blurRadius: 32, offset: Offset(0, 14)),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 150,
                padding: const EdgeInsets.fromLTRB(18, 16, 14, 14),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x99000000), Color(0x00000000)],
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          AppStrings.appName,
                          style: _display(context, 24, Colors.white),
                        ),
                      ),
                    ),
                    const ThemePickerButton(),
                    const SizedBox(width: 4),
                    const BrandBadge(size: 36),
                  ],
                ),
              ),
              ColoredBox(
                color: p.surface,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
                  child: _formBody(context, withThemeButton: false),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _formBody(BuildContext context, {required bool withThemeButton}) {
    final p = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: _display(context, 28, p.textStrong)),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    style: TextStyle(color: p.textMuted, fontSize: 14.5, height: 1.4),
                  ),
                ],
              ),
            ),
            if (withThemeButton) ...[
              const SizedBox(width: 12),
              const ThemePickerButton(),
            ],
          ],
        ),
        const SizedBox(height: 24),
        child,
      ],
    );
  }
}

/// The main button of a form. Shows a spinner while the request runs and ignores taps meanwhile.
class AuthSubmit extends StatelessWidget {
  const AuthSubmit({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
  });

  final String label;
  final VoidCallback onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      height: 50,
      child: ElevatedButton(
        onPressed: loading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          disabledBackgroundColor: tint(p.primary, 0.55),
          disabledForegroundColor: p.onPrimary,
        ),
        child: loading
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: p.onPrimary,
                ),
              )
            : Text(label),
      ),
    );
  }
}

/// A server message shown as a quiet bar with a coloured edge.
class AuthNotice extends StatelessWidget {
  const AuthNotice({super.key, required this.message, this.good = false});

  final String message;
  final bool good;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = good ? p.success : p.danger;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: tint(color, p.isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular((p.radius * 0.6).clamp(2.0, 12.0).toDouble()),
        border: Border(left: BorderSide(color: color, width: 3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            good ? Icons.check_circle_outline : Icons.error_outline,
            color: color,
            size: 19,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: p.textStrong, fontSize: 13.5, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class AuthDivider extends StatelessWidget {
  const AuthDivider({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      children: [
        Expanded(child: Divider(color: p.outline)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            label,
            style: TextStyle(color: p.textMuted, fontSize: 12.5, letterSpacing: 0.3),
          ),
        ),
        Expanded(child: Divider(color: p.outline)),
      ],
    );
  }
}

/// Google, GitHub and Facebook as full width buttons, the three providers the auth service accepts.
class SocialSignInGrid extends ConsumerWidget {
  const SocialSignInGrid({super.key, this.enabled = true});

  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SocialButton(
          brand: SocialBrand.google,
          enabled: enabled,
          onPressed: () => startGoogleSignIn(context, ref),
        ),
        const SizedBox(height: 10),
        SocialButton(
          brand: SocialBrand.github,
          enabled: enabled,
          onPressed: () => startGithubSignIn(context, ref),
        ),
        const SizedBox(height: 10),
        SocialButton(
          brand: SocialBrand.facebook,
          enabled: enabled,
          onPressed: () => startFacebookSignIn(context, ref),
        ),
      ],
    );
  }
}

/// A link style line under a form, such as "No account yet? Create one".
class AuthFooterLink extends StatelessWidget {
  const AuthFooterLink({
    super.key,
    required this.lead,
    required this.action,
    required this.onTap,
  });

  final String lead;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(lead, style: TextStyle(color: p.textMuted, fontSize: 14)),
        TextButton(onPressed: onTap, child: Text(action)),
      ],
    );
  }
}
