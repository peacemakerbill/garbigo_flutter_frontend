import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/features/ai/models/ai_models.dart';
import 'package:garbigo_frontend/features/ai/providers/ai_provider.dart';
import 'package:garbigo_frontend/features/ai/widgets/ai_bubble.dart';
import 'package:garbigo_frontend/features/ai/widgets/ai_sheets.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Garbigo AI: a chat where the signed in person can ask for anything their role can do. The assistant looks things up
/// at once, and asks for a yes before it changes anything.
class AiPage extends ConsumerStatefulWidget {
  const AiPage({super.key});

  @override
  ConsumerState<AiPage> createState() => _AiPageState();
}

class _AiPageState extends ConsumerState<AiPage> {
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final FocusNode _focus = FocusNode();

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _send([String? text]) {
    final value = (text ?? _input.text).trim();
    if (value.isEmpty) return;
    if (ref.read(aiProvider).sending) return;
    _input.clear();
    ref.read(aiProvider.notifier).send(value);
    _focus.requestFocus();
  }

  void _toEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(aiProvider);
    final notifier = ref.read(aiProvider.notifier);

    ref.listen<AiState>(aiProvider, (previous, next) {
      final grew = next.messages.length != (previous?.messages.length ?? 0);
      if (grew || next.sending != (previous?.sending ?? false)) _toEnd();
    });

    return LayoutBuilder(
      builder: (context, box) {
        final height = box.maxHeight.isFinite ? box.maxHeight : 640.0;
        return SizedBox(
          height: height,
          child: Column(
            children: [
              _Header(
                title: state.title,
                onNew: state.messages.isEmpty ? null : notifier.newChat,
                onHistory: () => showAiHistory(context, ref),
                onAbilities: () => showAiAbilities(context, ref),
              ),
              Expanded(child: _body(context, state, notifier)),
              if (state.ready) _Composer(controller: _input, focus: _focus, busy: state.sending, onSend: _send),
            ],
          ),
        );
      },
    );
  }

  Widget _body(BuildContext context, AiState state, AiNotifier notifier) {
    if (state.statusLoading && state.status == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.statusError != null && state.status == null) {
      return ErrorPane(message: state.statusError!, onRetry: notifier.loadStatus);
    }
    final status = state.status;
    if (status != null && !status.ready) {
      return EmptyPane(
        icon: Icons.auto_awesome_outlined,
        title: 'Garbigo AI is not available right now',
        message: status.notice ?? 'Please try again a little later.',
      );
    }
    if (state.messages.isEmpty && !state.sending) {
      return _Welcome(status: status, onPick: _send);
    }
    final items = state.messages;
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      itemCount: items.length + (state.sending ? 1 : 0),
      itemBuilder: (context, i) {
        if (i >= items.length) return const AiThinking();
        final m = items[i];
        return AiBubble(
          key: ValueKey(m.id),
          message: m,
          onConfirm: (ack) => notifier.confirm(m.id, acknowledged: ack),
          onCancel: () => notifier.cancel(m.id),
          onRetry: _send,
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.title, required this.onNew, required this.onHistory, required this.onAbilities});

  final String? title;
  final VoidCallback? onNew;
  final VoidCallback onHistory;
  final VoidCallback onAbilities;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.outline))),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: tint(p.primary, 0.14), shape: BoxShape.circle),
            child: Icon(Icons.auto_awesome, color: p.primary, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Garbigo AI',
                  style: TextStyle(color: p.textStrong, fontSize: 16, fontWeight: FontWeight.w700, fontFamily: p.displayFont),
                ),
                Text(
                  (title == null || title!.isEmpty) ? 'Ask for anything your account can do' : title!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: p.textMuted, fontSize: 12),
                ),
              ],
            ),
          ),
          IconButton(tooltip: 'What can it do', onPressed: onAbilities, icon: const Icon(Icons.lightbulb_outline)),
          IconButton(tooltip: 'Earlier chats', onPressed: onHistory, icon: const Icon(Icons.history)),
          IconButton(tooltip: 'New chat', onPressed: onNew, icon: const Icon(Icons.add_comment_outlined)),
        ],
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome({required this.status, required this.onPick});

  final AiStatus? status;
  final void Function(String text) onPick;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final name = (status?.name ?? '').trim();
    final first = name.isEmpty ? '' : name.split(' ').first;
    final suggestions = status?.suggestions ?? const <String>[];
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(color: tint(p.primary, 0.14), shape: BoxShape.circle),
                child: Icon(Icons.auto_awesome, size: 32, color: p.primary),
              ),
              const SizedBox(height: 18),
              Text(
                first.isEmpty ? 'How can I help?' : 'How can I help, $first?',
                textAlign: TextAlign.center,
                style: TextStyle(color: p.textStrong, fontSize: 24, fontWeight: FontWeight.w700, fontFamily: p.displayFont),
              ),
              const SizedBox(height: 8),
              Text(
                'I can do what you can do in Garbigo: look things up, book and track pickups, handle your wallet and messages. I always ask before I change anything.',
                textAlign: TextAlign.center,
                style: TextStyle(color: p.textMuted, fontSize: 14, height: 1.5),
              ),
              if (suggestions.isNotEmpty) ...[
                const SizedBox(height: 22),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final s in suggestions)
                      ActionChip(
                        label: Text(s),
                        onPressed: () => onPick(s),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 22),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.lock_outline, size: 14, color: p.textMuted),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Uses your own sign in. Passwords and card numbers are never shared with it.',
                      style: TextStyle(color: p.textMuted, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The message box. Enter sends, Shift and Enter makes a new line.
class _Composer extends StatelessWidget {
  const _Composer({required this.controller, required this.focus, required this.busy, required this.onSend});

  final TextEditingController controller;
  final FocusNode focus;
  final bool busy;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        decoration: BoxDecoration(color: p.background, border: Border(top: BorderSide(color: p.outline))),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: CallbackShortcuts(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.enter): onSend,
                },
                child: TextField(
                  controller: controller,
                  focusNode: focus,
                  minLines: 1,
                  maxLines: 5,
                  maxLength: 2000,
                  textInputAction: TextInputAction.newline,
                  keyboardType: TextInputType.multiline,
                  decoration: InputDecoration(
                    hintText: 'Ask Garbigo AI',
                    counterText: '',
                    filled: true,
                    fillColor: p.surface,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(p.radius + 6),
                      borderSide: BorderSide(color: p.outline),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(p.radius + 6),
                      borderSide: BorderSide(color: p.outline),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            IconButton.filled(
              tooltip: 'Send',
              onPressed: busy ? null : onSend,
              icon: busy
                  ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: p.onPrimary))
                  : const Icon(Icons.arrow_upward),
            ),
          ],
        ),
      ),
    );
  }
}
