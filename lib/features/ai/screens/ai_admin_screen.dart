import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/ui/toaster.dart';
import 'package:garbigo_frontend/features/ai/models/ai_studio_models.dart';
import 'package:garbigo_frontend/features/ai/providers/ai_studio_provider.dart';
import 'package:garbigo_frontend/features/ai/widgets/ai_provider_tab.dart';
import 'package:garbigo_frontend/features/ai/widgets/ai_settings_editor.dart';
import 'package:garbigo_frontend/features/ai/widgets/ai_settings_form.dart';
import 'package:garbigo_frontend/features/ai/widgets/ai_ui.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the administrator's controls for the assistant.
void openAiAdminSettings(BuildContext context) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AiAdminScreen()));
}

/// Everything an administrator can set for Garbigo AI: whether it is on, what it may do and for whom, the limits, how
/// documents and emails are made, and the mail account. Changes apply within seconds and need no restart.
class AiAdminScreen extends ConsumerStatefulWidget {
  const AiAdminScreen({super.key});

  @override
  ConsumerState<AiAdminScreen> createState() => _AiAdminScreenState();
}

class _AiAdminScreenState extends ConsumerState<AiAdminScreen> {
  @override
  void initState() {
    super.initState();
    // The screen is opened again and again, so it always starts by reading the current settings.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(aiAdminProvider.notifier).load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final state = ref.watch(aiAdminProvider);
    final notifier = ref.read(aiAdminProvider.notifier);
    final view = state.view;

    Widget body;
    if (state.loading && view == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (view == null) {
      body = ErrorPane(message: state.error ?? 'The settings could not be loaded.', onRetry: notifier.load);
    } else {
      body = AiSettingsEditor(
        view: view,
        saving: state.saving,
        onSave: notifier.save,
        onResetAll: notifier.resetAll,
        changedKeys: view.changed,
        tools: state.tools,
        resetLabel: 'Reset all administrator settings',
        resetWarning: 'Every administrator setting goes back to its default. The values set in the server environment stay.',
        header: _Summary(view: view, toolsOff: state.tools.where((t) => t.disabled).length),
        extraTabs: [
          AiExtraTab(title: 'Model provider', icon: Icons.hub_outlined, builder: (context) => const AiProviderTab()),
          AiExtraTab(title: 'Mail account', icon: Icons.alternate_email, builder: (context) => const _MailTab()),
        ],
      );
    }

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        title: const Text('Garbigo AI administration'),
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        actions: [
          IconButton(tooltip: 'Read again', onPressed: notifier.load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: SafeArea(child: body),
    );
  }
}

/// The state of the assistant at a glance.
class _Summary extends StatelessWidget {
  const _Summary({required this.view, required this.toolsOff});

  final AiSettingsView view;
  final int toolsOff;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final on = view.flag('general.enabled', fallback: true);
    final docs = view.flag('documents.enabled', fallback: true);
    final mail = view.mail;
    final money = view.flag('access.moneyTools', fallback: true);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: AiPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const AiAvatar(size: 38),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        view.text('general.assistantName', fallback: 'Garbigo AI'),
                        style: TextStyle(color: p.textStrong, fontSize: 16, fontWeight: FontWeight.w700, fontFamily: p.displayFont),
                      ),
                      Text(
                        'Changes apply within seconds. The keys are set on the server and are never shown.',
                        style: TextStyle(color: p.textMuted, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                AiPill(on ? 'Assistant on' : 'Assistant off', color: on ? p.success : p.danger, icon: on ? Icons.check_circle_outline : Icons.pause_circle_outline),
                AiPill(docs ? 'Documents on' : 'Documents off', color: docs ? p.success : p.textMuted, icon: Icons.description_outlined),
                AiPill(
                  mail == null ? 'Email unknown' : (mail.ready ? 'Email ready' : (mail.configured ? 'Email off' : 'Email not set up')),
                  color: mail != null && mail.ready ? p.success : p.warning,
                  icon: Icons.mail_outline,
                ),
                AiPill(money ? 'Money tools on' : 'Money tools off', color: money ? p.warning : p.textMuted, icon: Icons.payments_outlined),
                if (toolsOff > 0) AiPill('$toolsOff tools off', color: p.secondary, icon: Icons.block),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The mail account the assistant sends from (the one auth-service uses), a test button and the log of what was sent.
class _MailTab extends ConsumerStatefulWidget {
  const _MailTab();

  @override
  ConsumerState<_MailTab> createState() => _MailTabState();
}

class _MailTabState extends ConsumerState<_MailTab> {
  final TextEditingController _to = TextEditingController();
  bool _testing = false;

  @override
  void dispose() {
    _to.dispose();
    super.dispose();
  }

  Future<void> _test() async {
    setState(() => _testing = true);
    final result = await ref.read(aiAdminProvider.notifier).sendTest(_to.text);
    if (!mounted) return;
    setState(() => _testing = false);
    if (result.ok) {
      Toaster.success(result.message);
    } else {
      Toaster.error(result.message);
    }
  }

  String _when(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${t.day}/${t.month}/${t.year} ${two(t.hour)}:${two(t.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final state = ref.watch(aiAdminProvider);
    final mail = state.view?.mail;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AiPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Mail account',
                      style: TextStyle(color: p.textStrong, fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (mail != null)
                    AiPill(
                      mail.ready ? 'Ready' : (mail.configured ? 'Not ready' : 'Not set up'),
                      color: mail.ready ? p.success : p.warning,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (mail == null)
                Text('The mail status could not be read.', style: TextStyle(color: p.textMuted))
              else ...[
                _row(p, 'Server', mail.host.isEmpty ? 'Not set' : '${mail.host}:${mail.port}'),
                _row(p, 'Account', mail.username.isEmpty ? 'Not set' : mail.username),
                _row(p, 'Sends from', mail.from.isEmpty ? 'Not set' : mail.from),
                if (mail.problem != null && mail.problem!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline, size: 18, color: p.warning),
                      const SizedBox(width: 8),
                      Expanded(child: Text(mail.problem!, style: TextStyle(color: p.textStrong, fontSize: 13, height: 1.4))),
                    ],
                  ),
                ],
              ],
              const SizedBox(height: 10),
              Text(
                'The assistant uses the same MAIL_HOST, MAIL_PORT, MAIL_USERNAME and MAIL_PASSWORD as auth-service. They are set on the '
                'AI service itself and the password is never shown here.',
                style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.45),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _to,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(hintText: 'Send a test to (leave empty for your own address)', isDense: true),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.icon(
                    onPressed: _testing ? null : _test,
                    icon: _testing
                        ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: p.onPrimary))
                        : const Icon(Icons.send, size: 17),
                    label: const Text('Send test'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: Text('Recent emails', style: TextStyle(color: p.textStrong, fontSize: 15, fontWeight: FontWeight.w700))),
            TextButton.icon(
              onPressed: () => ref.read(aiAdminProvider.notifier).loadEmails(),
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Refresh'),
            ),
          ],
        ),
        if (state.emails.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Text('Nothing has been sent yet.', style: TextStyle(color: p.textMuted)),
          )
        else
          for (final e in state.emails.take(40))
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(p.radius),
                border: Border.all(color: p.outline),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(e.sent ? Icons.check_circle_outline : Icons.error_outline, size: 20, color: e.sent ? p.success : p.danger),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(e.subject, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w600)),
                        Text('To ${e.to}  ·  by ${e.userEmail}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.textMuted, fontSize: 12)),
                        if (e.attachments.isNotEmpty)
                          Text('Attached: ${e.attachments}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.textMuted, fontSize: 12)),
                        if (!e.sent && (e.error ?? '').isNotEmpty) Text(e.error!, style: TextStyle(color: p.danger, fontSize: 12)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(_when(e.at), style: TextStyle(color: p.textMuted, fontSize: 11.5)),
                ],
              ),
            ),
      ],
    );
  }

  Widget _row(GarbigoPalette p, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            SizedBox(width: 92, child: Text(label, style: TextStyle(color: p.textMuted, fontSize: 13))),
            Expanded(child: Text(value, style: TextStyle(color: p.textStrong, fontSize: 13, fontWeight: FontWeight.w600))),
          ],
        ),
      );
}
