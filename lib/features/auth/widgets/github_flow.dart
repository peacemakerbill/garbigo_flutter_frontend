import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/features/auth/providers/auth_provider.dart';
import 'package:url_launcher/url_launcher.dart';

/// GitHub sign in that works on every platform without native set up: the GitHub authorisation page opens in the
/// browser and the person pastes back the code from the address bar they land on. The auth service exchanges the code.
///
/// Run the app with `--dart-define=GITHUB_CLIENT_ID=...` (and optionally `GITHUB_REDIRECT_URI`) to enable it.
Future<void> startGithubSignIn(BuildContext context, WidgetRef ref) async {
  const clientId = String.fromEnvironment('GITHUB_CLIENT_ID');
  const redirect = String.fromEnvironment('GITHUB_REDIRECT_URI');
  if (clientId.isEmpty) {
    Helpers.showToast(
      'GitHub sign in is not set up. Start the app with --dart-define=GITHUB_CLIENT_ID=your_client_id',
      isError: true,
    );
    return;
  }
  final query = <String, String>{
    'client_id': clientId,
    'scope': 'read:user user:email',
    if (redirect.isNotEmpty) 'redirect_uri': redirect,
  };
  final uri = Uri.https('github.com', '/login/oauth/authorize', query);
  bool opened = false;
  try {
    opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    opened = false;
  }
  if (!opened) {
    Helpers.showToast('Could not open GitHub in the browser', isError: true);
    return;
  }
  if (!context.mounted) return;
  final entered = await showDialog<String>(
    context: context,
    builder: (_) => const _CodeDialog(),
  );
  final code = _extractCode(entered ?? '');
  if (code.isEmpty) return;
  await ref.read(authProvider.notifier).githubLoginWithCode(code);
}

String _extractCode(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return '';
  if (text.contains('code=')) {
    final uri = Uri.tryParse(text);
    final fromQuery = uri?.queryParameters['code'];
    if (fromQuery != null && fromQuery.isNotEmpty) return fromQuery;
    final start = text.indexOf('code=') + 5;
    final end = text.indexOf('&', start);
    return end == -1 ? text.substring(start) : text.substring(start, end);
  }
  return text;
}

class _CodeDialog extends StatefulWidget {
  const _CodeDialog();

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
        'Finish GitHub sign in',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Approve Garbigo on the GitHub page that just opened. When GitHub sends you back, copy the code from the '
              'address bar (the part after code=) or paste the whole address.',
              style: TextStyle(color: p.textMuted, height: 1.45),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Code or address',
              ),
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
