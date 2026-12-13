import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/features/ai/data/ai_repository.dart';
import 'package:garbigo_frontend/features/ai/models/ai_models.dart';
import 'package:garbigo_frontend/features/ai/providers/ai_provider.dart';
import 'package:material_ui/material_ui.dart';

String _ago(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'Just now';
  if (d.inHours < 1) return '${d.inMinutes} min ago';
  if (d.inDays < 1) return '${d.inHours} h ago';
  if (d.inDays < 7) return '${d.inDays} d ago';
  return '${t.day}/${t.month}/${t.year}';
}

/// Earlier chats. They are kept for 90 days and can be removed here at any time.
Future<void> showAiHistory(BuildContext context, WidgetRef ref) async {
  ref.read(aiProvider.notifier).loadChats();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => const _HistorySheet(),
  );
}

class _HistorySheet extends ConsumerWidget {
  const _HistorySheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final state = ref.watch(aiProvider);
    final notifier = ref.read(aiProvider.notifier);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Earlier chats',
                      style: TextStyle(color: p.textStrong, fontSize: 18, fontWeight: FontWeight.w700, fontFamily: p.displayFont),
                    ),
                  ),
                  if (state.chats.isNotEmpty)
                    TextButton(
                      onPressed: () async {
                        final sure = await showDialog<bool>(
                          context: context,
                          builder: (dialogContext) => AlertDialog(
                            title: const Text('Delete all chats?'),
                            content: const Text('Every saved chat with Garbigo AI is removed. This cannot be undone.'),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Keep them')),
                              FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Delete all')),
                            ],
                          ),
                        );
                        if (sure == true) {
                          await notifier.deleteAllChats();
                          if (context.mounted) Navigator.pop(context);
                        }
                      },
                      child: Text('Delete all', style: TextStyle(color: p.danger)),
                    ),
                ],
              ),
              Text(
                'Chats are kept for 90 days, then removed.',
                style: TextStyle(color: p.textMuted, fontSize: 12.5),
              ),
              const SizedBox(height: 10),
              if (state.chatsLoading && state.chats.isEmpty)
                const Padding(padding: EdgeInsets.all(28), child: Center(child: CircularProgressIndicator()))
              else if (state.chats.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Center(child: Text('No chats yet.', style: TextStyle(color: p.textMuted))),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: state.chats.length,
                    separatorBuilder: (context, index) => Divider(height: 1, color: p.outline),
                    itemBuilder: (context, i) {
                      final chat = state.chats[i];
                      final current = chat.id == state.conversationId;
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.chat_bubble_outline, color: current ? p.primary : p.textMuted),
                        title: Text(
                          chat.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: p.textStrong, fontWeight: current ? FontWeight.w700 : FontWeight.w500),
                        ),
                        subtitle: Text(_ago(chat.updatedAt), style: TextStyle(color: p.textMuted, fontSize: 12)),
                        trailing: IconButton(
                          tooltip: 'Delete this chat',
                          icon: Icon(Icons.delete_outline, color: p.textMuted),
                          onPressed: () => notifier.deleteChat(chat.id),
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          notifier.openChat(chat.id);
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What the assistant can do for this person, grouped by how careful it is: looking things up, small changes, and
/// anything that needs a confirmation.
Future<void> showAiAbilities(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => const _AbilitiesSheet(),
  );
}

final _abilitiesProvider = FutureProvider.autoDispose<List<AiToolInfo>>((ref) => ref.watch(aiRepositoryProvider).tools());

class _AbilitiesSheet extends ConsumerWidget {
  const _AbilitiesSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final tools = ref.watch(_abilitiesProvider);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'What Garbigo AI can do for you',
                style: TextStyle(color: p.textStrong, fontSize: 18, fontWeight: FontWeight.w700, fontFamily: p.displayFont),
              ),
              const SizedBox(height: 4),
              Text(
                'It uses your own sign in, so it can only do what you can do yourself. Anything that changes something waits for your yes, and payments need an extra tick.',
                style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.4),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: tools.when(
                  loading: () => const Padding(padding: EdgeInsets.all(28), child: Center(child: CircularProgressIndicator())),
                  error: (e, _) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text('The list could not be loaded right now.', style: TextStyle(color: p.textMuted)),
                  ),
                  data: (list) {
                    final lookups = list.where((t) => !t.needsConfirmation && t.risk == 'READ').toList();
                    final quick = list.where((t) => !t.needsConfirmation && t.risk != 'READ').toList();
                    final changes = list.where((t) => t.risk == 'WRITE').toList();
                    final money = list.where((t) => t.risk == 'MONEY').toList();
                    return ListView(
                      shrinkWrap: true,
                      children: [
                        _Group(title: 'Looks things up', icon: Icons.search, tools: lookups),
                        _Group(title: 'Does at once', icon: Icons.bolt_outlined, tools: quick),
                        _Group(title: 'Asks you first', icon: Icons.fact_check_outlined, tools: changes),
                        _Group(title: 'Asks you first, with a tick', icon: Icons.payments_outlined, tools: money),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.icon, required this.tools});

  final String title;
  final IconData icon;
  final List<AiToolInfo> tools;

  @override
  Widget build(BuildContext context) {
    if (tools.isEmpty) return const SizedBox.shrink();
    final p = context.palette;
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(left: 4, bottom: 8),
        leading: Icon(icon, color: p.primary, size: 20),
        title: Text('$title (${tools.length})', style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700, fontSize: 14)),
        children: [
          for (final t in tools)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Text('•  ${t.description}', style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.4)),
              ),
            ),
        ],
      ),
    );
  }
}
