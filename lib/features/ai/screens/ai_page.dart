import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/features/ai/models/ai_models.dart';
import 'package:garbigo_frontend/features/ai/providers/ai_provider.dart';
import 'package:garbigo_frontend/features/ai/providers/ai_studio_provider.dart';
import 'package:garbigo_frontend/features/ai/screens/ai_admin_screen.dart';
import 'package:garbigo_frontend/features/ai/screens/ai_settings_screen.dart';
import 'package:garbigo_frontend/features/ai/widgets/ai_bubble.dart';
import 'package:garbigo_frontend/features/ai/widgets/ai_sheets.dart';
import 'package:garbigo_frontend/features/ai/widgets/ai_ui.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Garbigo AI: a chat where the signed in person can ask for anything their role can do, including reports, documents
/// in any file type and emails. The assistant looks things up at once, and asks for a yes before it changes anything.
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

  /// Puts the start of a sentence in the box so the person can finish it.
  void _starter(String text) {
    _input.text = text;
    _input.selection = TextSelection.collapsed(offset: text.length);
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
    final studio = ref.watch(aiStudioProvider);
    final status = state.status;
    final enterToSend = studio.flag('app.enterToSend', fallback: true);

    ref.listen<AiState>(aiProvider, (previous, next) {
      final grew = next.messages.length != (previous?.messages.length ?? 0);
      final writing = next.liveText.length != (previous?.liveText.length ?? 0) || next.liveTool != previous?.liveTool;
      if (grew || writing || next.sending != (previous?.sending ?? false)) _toEnd();
    });

    return LayoutBuilder(
      builder: (context, box) {
        final height = box.maxHeight.isFinite ? box.maxHeight : 640.0;
        return SizedBox(
          height: height,
          child: Column(
            children: [
              _Header(
                name: status?.assistantName ?? 'Garbigo AI',
                title: state.title,
                isAdmin: status?.role == 'ADMIN',
                onNew: state.messages.isEmpty ? null : notifier.newChat,
                onHistory: () => showAiHistory(context, ref),
                onAbilities: () => showAiAbilities(context, ref),
                onSettings: () => openAiSettings(context),
                onAdmin: () => openAiAdminSettings(context),
              ),
              Expanded(child: _body(context, state, notifier)),
              if (state.ready)
                _Composer(
                  controller: _input,
                  focus: _focus,
                  busy: state.sending,
                  name: status?.assistantName ?? 'Garbigo AI',
                  enterToSend: enterToSend,
                  showStarters: status?.documents == true || status?.email == true,
                  canEmail: status?.email == true,
                  onSend: _send,
                  onStarter: _starter,
                ),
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
        title: '${status.assistantName} is not available right now',
        message: status.notice ?? 'Please try again a little later.',
      );
    }
    if (state.messages.isEmpty && !state.sending) {
      return _Welcome(status: status, onPick: _send, onStarter: _starter);
    }
    final items = state.messages;
    final compact = ref.watch(aiStudioProvider).flag('app.compact', fallback: false);
    return ListView.builder(
      controller: _scroll,
      padding: EdgeInsets.fromLTRB(16, compact ? 8 : 14, 16, 10),
      itemCount: items.length + (state.sending ? 1 : 0),
      itemBuilder: (context, i) {
        if (i >= items.length) return AiLive(text: state.liveText, tool: state.liveTool);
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
  const _Header({
    required this.name,
    required this.title,
    required this.isAdmin,
    required this.onNew,
    required this.onHistory,
    required this.onAbilities,
    required this.onSettings,
    required this.onAdmin,
  });

  final String name;
  final String? title;
  final bool isAdmin;
  final VoidCallback? onNew;
  final VoidCallback onHistory;
  final VoidCallback onAbilities;
  final VoidCallback onSettings;
  final VoidCallback onAdmin;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 6, 10),
      decoration: BoxDecoration(color: p.background, border: Border(bottom: BorderSide(color: p.outline))),
      child: Row(
        children: [
          const AiAvatar(size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: p.textStrong, fontSize: 16, fontWeight: FontWeight.w700, fontFamily: p.displayFont),
                ),
                Text(
                  (title == null || title!.isEmpty) ? 'Ask, make documents, send emails' : title!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: p.textMuted, fontSize: 12),
                ),
              ],
            ),
          ),
          IconButton(tooltip: 'New chat', onPressed: onNew, icon: const Icon(Icons.add_comment_outlined)),
          IconButton(tooltip: 'Earlier chats', onPressed: onHistory, icon: const Icon(Icons.history)),
          PopupMenuButton<String>(
            tooltip: 'More',
            icon: const Icon(Icons.more_vert),
            onSelected: (v) {
              switch (v) {
                case 'abilities':
                  onAbilities();
                case 'settings':
                  onSettings();
                case 'admin':
                  onAdmin();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'abilities',
                child: ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: Icon(Icons.lightbulb_outline), title: Text('What can it do')),
              ),
              const PopupMenuItem(
                value: 'settings',
                child: ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: Icon(Icons.tune), title: Text('My assistant settings')),
              ),
              if (isAdmin)
                const PopupMenuItem(
                  value: 'admin',
                  child: ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: Icon(Icons.admin_panel_settings_outlined), title: Text('Administration')),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome({required this.status, required this.onPick, required this.onStarter});

  final AiStatus? status;
  final void Function(String text) onPick;
  final void Function(String text) onStarter;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final name = (status?.name ?? '').trim();
    final first = name.isEmpty ? '' : name.split(' ').first;
    final suggestions = status?.suggestions ?? const <String>[];
    final greeting = (status?.greeting ?? '').trim();
    final docs = status?.documents == true;
    final mail = status?.email == true;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AiAvatar(size: 72),
              const SizedBox(height: 18),
              Text(
                first.isEmpty ? 'How can I help?' : 'How can I help, $first?',
                textAlign: TextAlign.center,
                style: TextStyle(color: p.textStrong, fontSize: 26, fontWeight: FontWeight.w800, fontFamily: p.displayFont),
              ),
              const SizedBox(height: 8),
              Text(
                greeting.isNotEmpty
                    ? greeting
                    : 'I can do what you can do in Garbigo: look things up, book and track pickups, handle your wallet and messages. '
                        'I always ask before I change anything.',
                textAlign: TextAlign.center,
                style: TextStyle(color: p.textMuted, fontSize: 14, height: 1.5),
              ),
              if (docs || mail) ...[
                const SizedBox(height: 18),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    if (docs)
                      _Capability(
                        icon: Icons.description_outlined,
                        title: 'Reports and documents',
                        text: 'PDF, Word, Excel, CSV, images and more, in a design you choose or describe.',
                        onTap: () => onStarter('Make a report about '),
                      ),
                    if (mail)
                      _Capability(
                        icon: Icons.mail_outline,
                        title: 'Email',
                        text: 'Send a document or a message by email, in a clean template.',
                        onTap: () => onStarter('Email a summary of my recent activity to '),
                      ),
                  ],
                ),
              ],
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

/// A card on the welcome screen that shows one thing the assistant can do and starts a sentence for it.
class _Capability extends StatelessWidget {
  const _Capability({required this.icon, required this.title, required this.text, required this.onTap});

  final IconData icon;
  final String title;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(p.radius + 2),
      child: Container(
        width: 290,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(p.radius + 2),
          border: Border.all(color: p.outline),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: tint(p.primary, 0.12), borderRadius: BorderRadius.circular(p.radius)),
              child: Icon(icon, color: p.primary, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700, fontSize: 14)),
                  const SizedBox(height: 3),
                  Text(text, style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.4)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The message box. When the person chose it in their settings, Enter sends and Shift and Enter makes a new line.
class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.focus,
    required this.busy,
    required this.name,
    required this.enterToSend,
    required this.showStarters,
    required this.canEmail,
    required this.onSend,
    required this.onStarter,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final bool busy;
  final String name;
  final bool enterToSend;
  final bool showStarters;
  final bool canEmail;
  final VoidCallback onSend;
  final void Function(String text) onStarter;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
        decoration: BoxDecoration(color: p.background, border: Border(top: BorderSide(color: p.outline))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showStarters)
              SizedBox(
                height: 38,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _Starter(icon: Icons.picture_as_pdf_outlined, label: 'Report', onTap: () => onStarter('Make a PDF report about ')),
                    _Starter(icon: Icons.table_chart_outlined, label: 'Spreadsheet', onTap: () => onStarter('Make an Excel spreadsheet of ')),
                    _Starter(icon: Icons.article_outlined, label: 'Word document', onTap: () => onStarter('Write a Word document about ')),
                    _Starter(icon: Icons.image_outlined, label: 'Image', onTap: () => onStarter('Make a PNG summary card of ')),
                    if (canEmail) _Starter(icon: Icons.mail_outline, label: 'Email', onTap: () => onStarter('Email ')),
                  ],
                ),
              ),
            if (showStarters) const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: CallbackShortcuts(
                    bindings: {
                      if (enterToSend) const SingleActivator(LogicalKeyboardKey.enter): onSend,
                    },
                    child: TextField(
                      controller: controller,
                      focusNode: focus,
                      minLines: 1,
                      maxLines: 6,
                      maxLength: 2000,
                      textInputAction: TextInputAction.newline,
                      keyboardType: TextInputType.multiline,
                      decoration: InputDecoration(
                        hintText: 'Ask $name, or describe a document or an email',
                        counterText: '',
                        filled: true,
                        fillColor: p.surface,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(p.radius + 10),
                          borderSide: BorderSide(color: p.outline),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(p.radius + 10),
                          borderSide: BorderSide(color: p.outline),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(p.radius + 10),
                          borderSide: BorderSide(color: p.primary, width: 1.5),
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
          ],
        ),
      ),
    );
  }
}

class _Starter extends StatelessWidget {
  const _Starter({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ActionChip(
        avatar: Icon(icon, size: 16, color: p.primary),
        label: Text(label),
        onPressed: onTap,
      ),
    );
  }
}
