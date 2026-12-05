import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/ui/toaster.dart';
import 'package:garbigo_frontend/features/messenger/chat_launcher.dart';
import 'package:garbigo_frontend/features/messenger/messenger_state.dart';
import 'package:garbigo_frontend/features/workspace/widgets/shell_navigation.dart';
import 'package:garbigo_frontend/features/messenger/messenger_api.dart';
import 'package:garbigo_frontend/features/messenger/messenger_models.dart';
import 'package:garbigo_frontend/features/messenger/people_picker.dart';
import 'package:material_ui/material_ui.dart';

/// The "New" button of the chat list: a private message to one person or a new group.
Future<void> startNewChat(BuildContext context, WidgetRef ref) async {
  final p = context.palette;
  final choice = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: p.surface,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: CircleAvatar(backgroundColor: p.primarySoft, child: Icon(Icons.person_add_alt_1, color: p.primary)),
            title: const Text('New message'),
            subtitle: const Text('Chat privately with one person'),
            onTap: () => Navigator.of(ctx).pop('private'),
          ),
          ListTile(
            leading: CircleAvatar(backgroundColor: p.primarySoft, child: Icon(Icons.group_add, color: p.primary)),
            title: const Text('New group'),
            subtitle: const Text('Chat with several people at once'),
            onTap: () => Navigator.of(ctx).pop('group'),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (choice == null || !context.mounted) return;
  if (choice == 'private') {
    final people = await pickPeople(context, title: 'New message', action: 'Chat', single: true);
    if (people == null || people.isEmpty || !context.mounted) return;
    await openChatWith(context, ref, userId: people.first.id, title: people.first.name);
  } else {
    await _newGroup(context, ref);
  }
}

Future<void> _newGroup(BuildContext context, WidgetRef ref) async {
  final people = await pickPeople(context, title: 'Add people to the group', action: 'Next');
  if (people == null || people.isEmpty || !context.mounted) return;

  final name = TextEditingController();
  final about = TextEditingController();
  final go = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: ctx.palette.surface,
      surfaceTintColor: Colors.transparent,
      title: const Text('Name the group'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(controller: name, autofocus: true, maxLength: 60, decoration: const InputDecoration(labelText: 'Group name')),
          const SizedBox(height: 8),
          TextField(
            controller: about,
            maxLength: 200,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'What it is for (optional)'),
          ),
          const SizedBox(height: 4),
          Text('${people.length} ${people.length == 1 ? 'person' : 'people'} will be added.', style: TextStyle(color: ctx.palette.textMuted)),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            if (name.text.trim().isEmpty) return;
            Navigator.of(ctx).pop(true);
          },
          child: const Text('Create'),
        ),
      ],
    ),
  );
  final groupName = name.text.trim();
  final description = about.text.trim();
  if (go != true || !context.mounted) return;

  try {
    final group = await ref.read(messengerApiProvider).createGroup(
          groupName,
          description: description,
          memberIds: people.map((e) => e.id).toList(),
        );
    ref.read(openChatProvider.notifier).state = OpenChat(id: group.chatId, title: group.name, photo: group.photo, groupId: group.id);
    ref.read(chatInfoOpenProvider.notifier).state = false;
    ref.read(shellRequestProvider.notifier).state = 'Messenger';
    ref.read(chatsProvider.notifier).load(quiet: true);
  } catch (e) {
    Toaster.error(describeServiceError(e));
  }
}

/// Used by the group page when a group needs more people.
Future<List<ChatPerson>?> pickMorePeople(BuildContext context, Set<String> already) =>
    pickPeople(context, title: 'Add people', action: 'Add', exclude: already);
