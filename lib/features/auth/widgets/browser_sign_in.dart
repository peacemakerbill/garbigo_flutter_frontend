import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/features/auth/providers/auth_provider.dart';
import 'package:garbigo_frontend/features/auth/services/social_auth_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Google, Facebook and GitHub sign in.
///
/// Phones use the Google and Facebook SDKs. Everywhere else the provider opens in the browser, the person approves
/// Garbigo, and the browser sends them back to the app, which reads the one time code by itself (see
/// [SocialAuthService]). Only when that is not possible does the person paste the address they land on.
///
/// The public ids go in a `config/env/*.local.json` file: GOOGLE_CLIENT_ID, FACEBOOK_APP_ID, GITHUB_CLIENT_ID and the
/// optional GOOGLE_REDIRECT_URI, FACEBOOK_REDIRECT_URI, GITHUB_REDIRECT_URI. Every redirect address must also be
/// listed in the provider's console. The default is http://localhost:3000.
Future<void> startGoogleSignIn(BuildContext context, WidgetRef ref) async {
  if (SocialAuthService.usesPhoneSdk) {
    await ref.read(authProvider.notifier).googleLogin();
    return;
  }
  await _browserSignIn(context, ref, SocialProvider.google);
}

Future<void> startFacebookSignIn(BuildContext context, WidgetRef ref) async {
  if (SocialAuthService.usesPhoneSdk) {
    await ref.read(authProvider.notifier).facebookLogin();
    return;
  }
  await _browserSignIn(context, ref, SocialProvider.facebook);
}

Future<void> startGithubSignIn(BuildContext context, WidgetRef ref) async {
  await _browserSignIn(context, ref, SocialProvider.github);
}

Future<void> _browserSignIn(BuildContext context, WidgetRef ref, SocialProvider provider) async {
  final reason = SocialAuthService.unavailableReason(provider);
  if (reason != null) {
    Helpers.showToast(reason, isError: true);
    return;
  }

  final plan = SocialAuthService.plan(provider);
  String? code;
  try {
    if (plan.automatic) {
      try {
        code = await SocialAuthService.capture(plan);
        if (code == null) return; // the person closed the page or said no
      } on SocialCaptureTimeout {
        // The browser never came back to the app. The page is still open, so the address can be pasted instead.
        if (!context.mounted) return;
        code = await _askForCode(context, plan.label, timedOut: true);
      }
    } else {
      final opened = await _open(plan.authorizeUri);
      if (!opened) {
        Helpers.showToast('Could not open ${plan.label} in the browser.', isError: true);
        return;
      }
      if (!context.mounted) return;
      code = await _askForCode(context, plan.label);
    }
  } on SocialAuthException catch (e) {
    Helpers.showToast(e.message, isError: true);
    return;
  }

  if (code == null || code.isEmpty) return;
  final auth = ref.read(authProvider.notifier);
  switch (provider) {
    case SocialProvider.google:
      await auth.googleLoginWithCode(code, plan.redirectForServer ?? '');
      break;
    case SocialProvider.facebook:
      await auth.facebookLoginWithCode(code, plan.redirectForServer ?? '');
      break;
    case SocialProvider.github:
      await auth.githubLoginWithCode(code);
      break;
  }
}

Future<bool> _open(Uri uri) async {
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

Future<String?> _askForCode(BuildContext context, String provider, {bool timedOut = false}) async {
  final entered = await showDialog<String>(
    context: context,
    builder: (_) => _CodeDialog(provider: provider, timedOut: timedOut),
  );
  final code = extractAuthCode(entered ?? '');
  return code.isEmpty ? null : code;
}

/// Takes either the bare code or the whole address the browser landed on, and returns the code.
String extractAuthCode(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return '';
  String code = text;
  if (text.contains('code=')) {
    final uri = Uri.tryParse(text);
    final fromQuery = uri?.queryParameters['code'];
    if (fromQuery != null && fromQuery.isNotEmpty) {
      code = fromQuery;
    } else {
      final start = text.indexOf('code=') + 5;
      final end = text.indexOf('&', start);
      code = Uri.decodeComponent(end == -1 ? text.substring(start) : text.substring(start, end));
    }
  }
  final hash = code.indexOf('#');
  if (hash != -1) code = code.substring(0, hash);
  return code.trim();
}

class _CodeDialog extends StatefulWidget {
  const _CodeDialog({required this.provider, required this.timedOut});

  final String provider;
  final bool timedOut;

  @override
  State<_CodeDialog> createState() => _CodeDialogState();
}

class _CodeDialogState extends State<_CodeDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final intro = widget.timedOut
        ? '${widget.provider} did not send you back to Garbigo by itself. If you approved Garbigo on the '
            '${widget.provider} page, copy the address from the address bar (or just the part after code=) and paste it '
            'here. Otherwise close this and check that http://localhost:3000 is allowed as a redirect address for the '
            'app in the ${widget.provider} console.'
        : 'Approve Garbigo on the ${widget.provider} page that just opened. When ${widget.provider} sends you back, '
            'copy the address from the address bar (or just the part after code=) and paste it here. The page may say '
            'it cannot be reached. That is expected, the address is what matters. The code works once and expires '
            'quickly, so paste it straight away.';
    return AlertDialog(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(p.radius),
        side: BorderSide(color: p.outline),
      ),
      title: Text(
        'Finish ${widget.provider} sign in',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(intro, style: TextStyle(color: p.textMuted, height: 1.45)),
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Code or address'),
              onSubmitted: (value) => Navigator.of(context).pop(value),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: const Text('Continue'),
        ),
      ],
    );
  }
}
