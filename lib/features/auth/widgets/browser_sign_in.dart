import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/features/auth/providers/auth_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Google and Facebook sign in.
///
/// On Android and iOS the provider's own SDK is used. Those SDKs do not exist for a browser tab or for Linux, Windows and
/// macOS desktop, so there the person approves Garbigo on the provider's page in the browser and pastes the code from
/// the address bar they land on, exactly like GitHub. The auth service trades the code with the provider.
///
/// Start the app with these keys in a `config/env/*.local.json` file (they are public ids, never secrets):
/// GOOGLE_CLIENT_ID, GOOGLE_REDIRECT_URI, FACEBOOK_APP_ID, FACEBOOK_REDIRECT_URI.
/// The redirect addresses must also be listed in the Google and Facebook consoles. The default is http://localhost:3000.
const String _googleClientId = String.fromEnvironment('GOOGLE_CLIENT_ID');
const String _googleRedirectSetting = String.fromEnvironment('GOOGLE_REDIRECT_URI');
const String _facebookAppId = String.fromEnvironment('FACEBOOK_APP_ID');
const String _facebookRedirectSetting = String.fromEnvironment('FACEBOOK_REDIRECT_URI');
const String _defaultRedirect = 'http://localhost:3000';

/// A key that is present but empty in the settings file counts as not set, so the default still applies.
String get _googleRedirect => _googleRedirectSetting.isEmpty ? _defaultRedirect : _googleRedirectSetting;
String get _facebookRedirect => _facebookRedirectSetting.isEmpty ? _defaultRedirect : _facebookRedirectSetting;

bool get _usesPhoneSdk =>
    !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

Future<void> startGoogleSignIn(BuildContext context, WidgetRef ref) async {
  final auth = ref.read(authProvider.notifier);
  if (_usesPhoneSdk) {
    await auth.googleLogin();
    return;
  }
  if (_googleClientId.isEmpty) {
    Helpers.showToast(
      'Google sign in is not set up for this build. Add GOOGLE_CLIENT_ID to config/env/development.local.json and '
      'start the app with that file.',
      isError: true,
    );
    return;
  }
  final uri = Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
    'client_id': _googleClientId,
    'redirect_uri': _googleRedirect,
    'response_type': 'code',
    'scope': 'openid email profile',
    'prompt': 'select_account',
  });
  final code = await _askForCode(context, uri, 'Google');
  if (code.isEmpty) return;
  await auth.googleLoginWithCode(code, _googleRedirect);
}

Future<void> startFacebookSignIn(BuildContext context, WidgetRef ref) async {
  final auth = ref.read(authProvider.notifier);
  if (_usesPhoneSdk) {
    await auth.facebookLogin();
    return;
  }
  if (_facebookAppId.isEmpty) {
    Helpers.showToast(
      'Facebook sign in is not set up for this build. Add FACEBOOK_APP_ID to config/env/development.local.json and '
      'start the app with that file.',
      isError: true,
    );
    return;
  }
  final uri = Uri.https('www.facebook.com', '/v19.0/dialog/oauth', {
    'client_id': _facebookAppId,
    'redirect_uri': _facebookRedirect,
    'response_type': 'code',
    'scope': 'email,public_profile',
  });
  final code = await _askForCode(context, uri, 'Facebook');
  if (code.isEmpty) return;
  await auth.facebookLoginWithCode(code, _facebookRedirect);
}

Future<String> _askForCode(BuildContext context, Uri uri, String provider) async {
  bool opened = false;
  try {
    opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    opened = false;
  }
  if (!opened) {
    Helpers.showToast('Could not open $provider in the browser', isError: true);
    return '';
  }
  if (!context.mounted) return '';
  final entered = await showDialog<String>(
    context: context,
    builder: (_) => _CodeDialog(provider: provider),
  );
  return extractAuthCode(entered ?? '');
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
  const _CodeDialog({required this.provider});

  final String provider;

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
            Text(
              'Approve Garbigo on the ${widget.provider} page that just opened. When ${widget.provider} sends you '
              'back, copy the address from the address bar (or just the part after code=) and paste it here. '
              'The page may say it cannot be reached. That is expected, the address is what matters. '
              'The code works once and expires quickly, so paste it straight away.',
              style: TextStyle(color: p.textMuted, height: 1.45),
            ),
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
