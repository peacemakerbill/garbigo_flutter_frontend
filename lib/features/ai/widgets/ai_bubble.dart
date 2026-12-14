import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/features/ai/models/ai_models.dart';
import 'package:garbigo_frontend/features/ai/providers/ai_studio_provider.dart';
import 'package:garbigo_frontend/features/ai/widgets/ai_confirm_card.dart';
import 'package:garbigo_frontend/features/ai/widgets/ai_document_card.dart';
import 'package:garbigo_frontend/features/ai/widgets/ai_rich_text.dart';
import 'package:garbigo_frontend/features/ai/widgets/ai_screens.dart';
import 'package:garbigo_frontend/features/ai/widgets/ai_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// One turn of the conversation: the person's words on the right, the assistant's on the left with what it did,
/// any change waiting for a yes, the documents it made (with buttons to download, email or restyle them), and buttons to
/// open the screens or links it mentioned. The person's own settings decide whether the steps show and how tight it is.
class AiBubble extends ConsumerWidget {
  const AiBubble({
    super.key,
    required this.message,
    required this.onConfirm,
    required this.onCancel,
    required this.onRetry,
  });

  final AiMessage message;
  final void Function(bool acknowledged) onConfirm;
  final VoidCallback onCancel;
  final void Function(String text) onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final mine = message.sender == AiSender.user;
    final failed = message.isError;
    final width = MediaQuery.sizeOf(context).width;
    final maxWidth = width < 700 ? width * 0.88 : 640.0;
    final links = mine ? const <String>[] : AiRichText.linksIn(message.text);
    final studio = ref.watch(aiStudioProvider);
    final showSteps = studio.flag('app.showSteps', fallback: true);
    final compact = studio.flag('app.compact', fallback: false);

    final Color fill = mine ? p.primary : (failed ? tint(p.danger, 0.1) : p.surface);
    final Color ink = mine ? p.onPrimary : p.textStrong;

    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 3 : 6),
      child: Row(
        mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!mine) const AiAvatar(size: 32),
          if (!mine) const SizedBox(width: 10),
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Column(
                crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                children: [
                  if (showSteps && message.steps.isNotEmpty) _Steps(steps: message.steps),
                  if (message.text.trim().isNotEmpty)
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 14, vertical: compact ? 8 : 11),
                      decoration: BoxDecoration(
                        color: fill,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(p.radius + 4),
                          topRight: Radius.circular(p.radius + 4),
                          bottomLeft: Radius.circular(mine ? p.radius + 4 : 4),
                          bottomRight: Radius.circular(mine ? 4 : p.radius + 4),
                        ),
                        border: mine ? null : Border.all(color: failed ? tint(p.danger, 0.4) : p.outline),
                      ),
                      child: failed
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(Icons.error_outline, size: 18, color: p.danger),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(message.text, style: TextStyle(color: p.textStrong, fontSize: 14, height: 1.45)),
                                ),
                              ],
                            )
                          : AiRichText(message.text, color: ink),
                    ),
                  if (failed && message.retryText != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: TextButton.icon(
                        onPressed: () => onRetry(message.retryText!),
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text('Try again'),
                      ),
                    ),
                  for (final doc in message.documents)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: AiDocumentCard(key: ValueKey('doc-${doc.id}'), document: doc, onDescribe: onRetry),
                    ),
                  if (message.pending != null)
                    AiConfirmCard(
                      pending: message.pending!,
                      state: message.pendingState,
                      onConfirm: onConfirm,
                      onCancel: onCancel,
                    ),
                  if (message.screens.isNotEmpty || links.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final key in message.screens)
                            if (AiScreens.known(key))
                              ActionChip(
                                avatar: Icon(Icons.open_in_new, size: 16, color: p.primary),
                                label: Text('Open ${AiScreens.titleOf(key)}'),
                                onPressed: () => AiScreens.open(ref, key),
                              ),
                          for (final link in links.take(3))
                            ActionChip(
                              avatar: Icon(Icons.link, size: 16, color: p.primary),
                              label: Text(_short(link)),
                              onPressed: () => launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _short(String link) {
    final uri = Uri.tryParse(link);
    if (uri == null || uri.host.isEmpty) return link;
    return uri.host;
  }
}

/// A line of small chips that say what the assistant looked up or did, so nothing happens out of sight.
class _Steps extends StatelessWidget {
  const _Steps({required this.steps});

  final List<AiStep> steps;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final s in steps)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: tint(s.ok ? p.primary : p.danger, 0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(s.ok ? Icons.check : Icons.close, size: 13, color: s.ok ? p.primary : p.danger),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(s.label, style: TextStyle(color: p.textMuted, fontSize: 11.5, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The answer while it is still being written: the words so far in a bubble that grows, and a small line saying which
/// step the assistant is on. Before the first word there are only the three dots.
class AiLive extends StatelessWidget {
  const AiLive({super.key, required this.text, this.tool});

  final String text;
  final String? tool;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final writing = text.trim().isNotEmpty;
    final step = (tool ?? '').trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (writing)
          AiBubble(
            key: const ValueKey('live'),
            message: AiMessage(id: 'live', sender: AiSender.assistant, text: text, at: DateTime.now()),
            onConfirm: (_) {},
            onCancel: () {},
            onRetry: (_) {},
          )
        else
          const AiThinking(),
        if (step.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 42, top: 2, bottom: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 1.8, color: p.textMuted)),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    step,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: p.textMuted, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Three dots that rise and fall while the assistant works.
class AiThinking extends StatefulWidget {
  const AiThinking({super.key});

  @override
  State<AiThinking> createState() => _AiThinkingState();
}

class _AiThinkingState extends State<AiThinking> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          const AiAvatar(size: 32),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(p.radius + 4),
              border: Border.all(color: p.outline),
            ),
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) {
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < 3; i++)
                      Padding(
                        padding: EdgeInsets.only(right: i == 2 ? 0 : 5),
                        child: Transform.translate(
                          offset: Offset(0, -3.5 * _wave(_c.value, i)),
                          child: Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: tint(p.primary, 0.45 + 0.5 * _wave(_c.value, i)),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// A value from 0 to 1 that peaks at a different moment for each dot.
  double _wave(double t, int index) {
    final shifted = (t - index * 0.18) % 1.0;
    final x = shifted < 0 ? shifted + 1 : shifted;
    return x < 0.5 ? x * 2 : (1 - x) * 2;
  }
}
