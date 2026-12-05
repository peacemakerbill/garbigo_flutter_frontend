import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/files/download_url.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/ui/toaster.dart';
import 'package:garbigo_frontend/features/auth/providers/user_provider.dart';
import 'package:garbigo_frontend/features/calls/call_controller.dart';
import 'package:garbigo_frontend/features/calls/call_format.dart';
import 'package:garbigo_frontend/features/calls/call_models.dart';
import 'package:garbigo_frontend/features/calls/call_providers.dart';
import 'package:garbigo_frontend/features/calls/call_repository.dart';
import 'package:garbigo_frontend/features/messenger/attachment_widgets.dart' show openFileOutside;
import 'package:garbigo_frontend/features/messenger/messenger_api.dart';
import 'package:garbigo_frontend/features/messenger/messenger_common.dart' show ChatAvatar;
import 'package:garbigo_frontend/features/messenger/messenger_models.dart';
import 'package:garbigo_frontend/features/messenger/messenger_state.dart';
import 'package:garbigo_frontend/features/messenger/people_picker.dart';
import 'package:garbigo_frontend/features/workspace/widgets/shell_navigation.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the Calls page inside the dashboard, so the menus stay where they are, or as a page of its own when there is no
/// dashboard around.
void openCalls(BuildContext context) {
  final stack = ShellNavigator.state;
  final route = MaterialPageRoute<void>(builder: (_) => const CallsPage());
  if (stack != null) {
    stack.push(route);
  } else {
    Navigator.of(context).push(route);
  }
}

/// Opens the details of one call: who was in it, its recordings and its chat.
void openCallDetails(BuildContext context, String callId) {
  final stack = ShellNavigator.state;
  final route = MaterialPageRoute<void>(builder: (_) => CallDetailsPage(callId: callId));
  if (stack != null) {
    stack.push(route);
  } else {
    Navigator.of(context).push(route);
  }
}

/// Calls made and missed, call links, and the switch that lets administrators allow recording.
class CallsPage extends ConsumerWidget {
  const CallsPage({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(callHistoryProvider);
    ref.invalidate(callSettingsProvider);
    await ref.read(callHistoryProvider.future);
  }

  Future<CallMedia?> _askMedia(BuildContext context, String title) {
    final p = context.palette;
    return showModalBottomSheet<CallMedia>(
      context: context,
      backgroundColor: p.surface,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
              child: Align(alignment: Alignment.centerLeft, child: Text(title, style: TextStyle(color: p.textStrong, fontSize: 17, fontWeight: FontWeight.w800))),
            ),
            ListTile(leading: const Icon(Icons.videocam_outlined), title: const Text('Video'), onTap: () => Navigator.of(ctx).pop(CallMedia.video)),
            ListTile(leading: const Icon(Icons.call_outlined), title: const Text('Voice only'), onTap: () => Navigator.of(ctx).pop(CallMedia.audio)),
          ],
        ),
      ),
    );
  }

  Future<void> _newCall(BuildContext context, WidgetRef ref) async {
    final picked = await pickPeople(context, title: 'Call someone', action: 'Call', single: true);
    if (picked == null || picked.isEmpty || !context.mounted) return;
    final media = await _askMedia(context, 'Call ${picked.first.name}');
    if (media == null) return;
    try {
      final chatId = await ref.read(messengerApiProvider).openPrivate(picked.first.id);
      await ref.read(callProvider.notifier).startCall(chatId, media);
    } catch (e) {
      Toaster.error(describeServiceError(e));
    }
  }

  Future<void> _createLink(BuildContext context, WidgetRef ref) async {
    final media = await _askMedia(context, 'Create a call link');
    if (media == null) return;
    await ref.read(callProvider.notifier).createLinkAndJoin(media: media);
  }

  Future<void> _joinWithLink(BuildContext context, WidgetRef ref) async {
    final box = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Join with a call link'),
        content: TextField(controller: box, autofocus: true, decoration: const InputDecoration(hintText: 'Paste the link or code')),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(box.text), child: const Text('Continue')),
        ],
      ),
    );
    box.dispose();
    if (text == null || text.trim().isEmpty || !context.mounted) return;
    final code = CallController.linkCodeOf(text);
    if (code.isEmpty) {
      Toaster.error('That is not a call link.');
      return;
    }
    CallLinkPreview preview;
    try {
      preview = await ref.read(callRepositoryProvider).previewLink(code);
    } catch (e) {
      Toaster.error(describeServiceError(e));
      return;
    }
    if (!context.mounted) return;
    final blocked = preview.locked ? 'The host has locked this call.' : (preview.full ? 'This call is full.' : (!preview.joinable ? 'This call has ended or the link has expired.' : null));
    final join = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((preview.title ?? '').isNotEmpty ? preview.title! : '${preview.media == CallMedia.video ? 'Video' : 'Voice'} call'),
        content: Text(
          '${preview.hostName.isEmpty ? 'Hosted on Garbigo' : 'Hosted by ${preview.hostName}'}\n'
          '${preview.participantCount == 0 ? 'Nobody is on the call yet.' : (preview.participantCount == 1 ? '1 person is on the call.' : '${preview.participantCount} people are on the call.')}'
          '${blocked == null ? '' : '\n\n$blocked'}',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          if (blocked == null) FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Join call')),
        ],
      ),
    );
    if (join == true) await ref.read(callProvider.notifier).joinLink(code);
  }

  Future<void> _clear(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear call history?'),
        content: const Text('This removes the list from your account. The people you called keep their own history.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Clear')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(callRepositoryProvider).clearHistory();
      ref.invalidate(callHistoryProvider);
    } catch (e) {
      Toaster.error(describeServiceError(e));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final history = ref.watch(callHistoryProvider);
    final settings = ref.watch(callSettingsProvider).value;
    final me = ref.watch(userProvider).user?.id ?? '';
    final chats = ref.watch(chatsProvider.select((s) => s.chats)) ?? const <ChatSummary>[];
    final byChat = <String, ChatSummary>{for (final c in chats) c.id: c};
    final busy = ref.watch(callProvider.select((s) => s.busy));

    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(4, 8, 12, 8),
              decoration: BoxDecoration(color: p.surface, border: Border(bottom: BorderSide(color: p.outline))),
              child: Row(
                children: [
                  IconButton(tooltip: 'Back', onPressed: () => Navigator.of(context).maybePop(), icon: Icon(Icons.arrow_back, color: p.textStrong)),
                  Expanded(child: Text('Calls', style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontSize: 20, fontWeight: FontWeight.w800))),
                  FilledButton.icon(
                    onPressed: busy ? null : () => _newCall(context, ref),
                    icon: const Icon(Icons.add_call, size: 18),
                    label: const Text('New call'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => _refresh(ref),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.only(bottom: 40),
                  children: [
                    _Action(icon: Icons.add_link, title: 'Create call link', subtitle: 'Invite anyone, even people outside your chats', onTap: busy ? null : () => _createLink(context, ref)),
                    _Action(icon: Icons.link, title: 'Join with a link', subtitle: 'Paste a call link you were sent', onTap: () => _joinWithLink(context, ref)),
                    if (settings != null && settings.canManage) _RecordingSwitch(settings: settings),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 16, 8, 4),
                      child: Row(
                        children: [
                          Expanded(child: Text('Recent calls', style: TextStyle(color: p.textMuted, fontWeight: FontWeight.w800, fontSize: 13))),
                          if (history.value?.isNotEmpty ?? false) TextButton(onPressed: () => _clear(context, ref), child: const Text('Clear')),
                        ],
                      ),
                    ),
                    history.when(
                      loading: () => const SizedBox(height: 240, child: LoadingPane()),
                      error: (e, _) => SizedBox(height: 280, child: ErrorPane(message: describeServiceError(e), onRetry: () => ref.invalidate(callHistoryProvider))),
                      data: (calls) {
                        if (calls.isEmpty) {
                          return const SizedBox(
                            height: 280,
                            child: EmptyPane(
                              title: 'No calls yet',
                              message: 'Open a chat and tap the phone or camera icon to call. In a group, everyone is rung at once.',
                              icon: Icons.call_outlined,
                            ),
                          );
                        }
                        return Column(children: [for (final c in calls) _CallRow(call: c, me: me, chat: c.chatId == null ? null : byChat[c.chatId])]);
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.title, required this.subtitle, required this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
      leading: CircleAvatar(radius: 22, backgroundColor: p.primarySoft, child: Icon(icon, color: p.primary)),
      title: Text(title, style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w800)),
      subtitle: Text(subtitle, style: TextStyle(color: p.textMuted)),
      onTap: onTap,
    );
  }
}

/// Administrators only: whether hosts may record calls. Everyone in a recorded call sees a red Recording sign.
class _RecordingSwitch extends ConsumerStatefulWidget {
  const _RecordingSwitch({required this.settings});

  final CallSettings settings;

  @override
  ConsumerState<_RecordingSwitch> createState() => _RecordingSwitchState();
}

class _RecordingSwitchState extends ConsumerState<_RecordingSwitch> {
  bool _busy = false;

  Future<void> _set(bool on) async {
    setState(() => _busy = true);
    try {
      await ref.read(callRepositoryProvider).setRecordingEnabled(on);
      ref.invalidate(callSettingsProvider);
    } catch (e) {
      Toaster.error(describeServiceError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = widget.settings;
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 8, 18, 0),
      decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(p.radius), border: Border.all(color: p.outline)),
      child: Column(
        children: [
          SwitchListTile(
            value: s.recordingEnabled,
            onChanged: _busy ? null : _set,
            title: Text('Allow call recording', style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w800)),
            subtitle: Text(
              s.recordingEnabled ? 'Hosts and co-hosts can record. Everyone in the call is told.' : 'Off. No recording controls show in calls.',
              style: TextStyle(color: p.textMuted),
            ),
          ),
          if (s.recordingEnabled && !s.storageReady)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text(s.storageProblem ?? 'Recording storage is not ready.', style: TextStyle(color: p.danger, fontSize: 13)),
            ),
        ],
      ),
    );
  }
}

class _CallRow extends ConsumerWidget {
  const _CallRow({required this.call, required this.me, this.chat});

  final CallInfo call;
  final String me;
  final ChatSummary? chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final out = outcomeOf(call, me);
    final head = call.headPerson(me);
    final title = chat?.title ?? call.titleFor(me);
    final group = call.kind != CallKind.private || (chat?.isGroup ?? false);
    final picture = chat?.photo ?? head?.picture;
    final canCallBack = call.chatId != null && !call.isOpen;
    final extra = group && call.joined.isNotEmpty ? ', ${call.joined.length} joined' : '';
    final color = out.bad ? p.danger : p.textMuted;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
      leading: ChatAvatar(name: title, photo: picture, radius: 24),
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, color: out.bad ? p.danger : p.textStrong)),
      subtitle: Row(
        children: [
          Icon(out.icon, size: 15, color: color),
          const SizedBox(width: 5),
          Flexible(child: Text('${out.text}$extra, ${callWhen(call.createdAt)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: color))),
          if (call.recordingEnabled && call.recordingCount > 0) ...[
            const SizedBox(width: 8),
            Icon(Icons.videocam, size: 15, color: p.primary),
            const SizedBox(width: 3),
            Text(call.recordingCount == 1 ? 'Recording' : '${call.recordingCount} recordings', style: TextStyle(color: p.primary, fontSize: 12.5, fontWeight: FontWeight.w700)),
          ],
        ],
      ),
      trailing: call.isOpen
          ? FilledButton(onPressed: () => ref.read(callProvider.notifier).joinCall(call.id), child: const Text('Join'))
          : (canCallBack
              ? IconButton(
                  tooltip: call.isVideo ? 'Video call' : 'Voice call',
                  icon: Icon(call.isVideo ? Icons.videocam_outlined : Icons.call_outlined, color: p.primary),
                  onPressed: () => ref.read(callProvider.notifier).startCall(call.chatId!, call.media),
                )
              : null),
      onTap: () => openCallDetails(context, call.id),
    );
  }
}

/// One call: how it went, who was in it, its recordings and the chat that was written during it.
class CallDetailsPage extends ConsumerWidget {
  const CallDetailsPage({super.key, required this.callId});

  final String callId;

  String _hhmm(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  String _size(int bytes) {
    if (bytes <= 0) return '';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  /// The name offered in the Save dialog, the same one the server gives the video.
  String _recordingFileName(CallRecording r) {
    final t = r.createdAt?.toLocal();
    if (t == null) return 'Call recording.mp4';
    String two(int n) => n.toString().padLeft(2, '0');
    return 'Call recording ${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}.${two(t.minute)}.mp4';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final details = ref.watch(callDetailsProvider(callId));
    final me = ref.watch(userProvider).user?.id ?? '';

    Widget label(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 6),
          child: Text(text, style: TextStyle(color: p.textMuted, fontWeight: FontWeight.w800, fontSize: 13)),
        );

    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(4, 8, 12, 8),
              decoration: BoxDecoration(color: p.surface, border: Border(bottom: BorderSide(color: p.outline))),
              child: Row(
                children: [
                  IconButton(tooltip: 'Back', onPressed: () => Navigator.of(context).maybePop(), icon: Icon(Icons.arrow_back, color: p.textStrong)),
                  Expanded(child: Text('Call details', style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontSize: 20, fontWeight: FontWeight.w800))),
                ],
              ),
            ),
            Expanded(
              child: details.when(
                loading: () => const LoadingPane(),
                error: (e, _) => ErrorPane(message: describeServiceError(e), onRetry: () => ref.invalidate(callDetailsProvider(callId))),
                data: (d) {
                  final call = d.call;
                  final out = outcomeOf(call, me);
                  return ListView(
                    padding: const EdgeInsets.only(bottom: 40),
                    children: [
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                        leading: CircleAvatar(radius: 24, backgroundColor: p.primarySoft, child: Icon(call.isVideo ? Icons.videocam : Icons.call, color: p.primary)),
                        title: Text(call.titleFor(me), style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w800, fontSize: 17)),
                        subtitle: Text('${call.isVideo ? 'Video' : 'Voice'} call, ${out.text}, ${callWhen(call.createdAt)}', style: TextStyle(color: out.bad ? p.danger : p.textMuted)),
                        trailing: call.isOpen
                            ? FilledButton(onPressed: () => ref.read(callProvider.notifier).joinCall(call.id), child: const Text('Join'))
                            : (call.chatId == null
                                ? null
                                : FilledButton.icon(
                                    onPressed: () => ref.read(callProvider.notifier).startCall(call.chatId!, call.media),
                                    icon: const Icon(Icons.call, size: 18),
                                    label: const Text('Call again'),
                                  )),
                      ),
                      label('People'),
                      for (final person in call.people.where((x) => x.state != PersonState.removed))
                        ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 18),
                          leading: ChatAvatar(name: person.name, photo: person.picture, radius: 18),
                          title: Text(person.userId == me ? 'You' : person.name, style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700)),
                          subtitle: Text(
                            switch (person.state) {
                              PersonState.joined => person.role == CallRole.member ? 'Joined' : (person.role == CallRole.host ? 'Host' : 'Co-host'),
                              PersonState.invited => 'Ringing',
                              PersonState.declined => 'Declined',
                              PersonState.missed => 'Missed it',
                              PersonState.left => person.joinedAt == null ? 'Did not join' : 'Left',
                              PersonState.removed => 'Removed',
                            },
                            style: TextStyle(color: p.textMuted),
                          ),
                        ),
                      if (call.recordingEnabled) ...[
                        label('Recordings'),
                        if (d.recordings.isEmpty)
                          Padding(padding: const EdgeInsets.symmetric(horizontal: 18), child: Text('No recordings for this call.', style: TextStyle(color: p.textMuted)))
                        else
                          for (final r in d.recordings)
                            ListTile(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 18),
                              leading: Icon(r.isReady ? Icons.play_circle_outline : (r.state == RecState.failed ? Icons.error_outline : Icons.hourglass_empty), color: r.state == RecState.failed ? p.danger : p.primary),
                              title: Text('${callWhen(r.createdAt)}${r.startedByName.isEmpty ? '' : ', by ${r.startedByName}'}', style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700)),
                              subtitle: Text(
                                r.isReady
                                    ? [durationText(r.durationSeconds), _size(r.sizeBytes)].where((x) => x.isNotEmpty).join(', ')
                                    : (r.state == RecState.failed ? (r.error ?? 'The recording failed.') : 'Still being saved'),
                                style: TextStyle(color: p.textMuted),
                              ),
                              onTap: r.isReady ? () => openFileOutside(r.playUrl) : null,
                              trailing: (r.isReady || r.canDelete)
                                  ? Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (r.isReady)
                                          IconButton(
                                            tooltip: 'Save recording',
                                            icon: Icon(Icons.download_outlined, color: p.primary),
                                            onPressed: () => downloadUrlAs(r.playUrl, _recordingFileName(r), sizeBytes: r.sizeBytes),
                                          ),
                                        if (r.canDelete)
                                          IconButton(
                                            tooltip: 'Delete recording',
                                            icon: Icon(Icons.delete_outline, color: p.danger),
                                            onPressed: () async {
                                              try {
                                                await ref.read(callRepositoryProvider).deleteRecording(call.id, r.id);
                                                ref.invalidate(callDetailsProvider(callId));
                                              } catch (e) {
                                                Toaster.error(describeServiceError(e));
                                              }
                                            },
                                          ),
                                      ],
                                    )
                                  : null,
                            ),
                      ],
                      label('Chat during the call'),
                      if (!d.chatAllowed)
                        Padding(padding: const EdgeInsets.symmetric(horizontal: 18), child: Text('Only people who were in the call can read its chat.', style: TextStyle(color: p.textMuted)))
                      else if (d.messages.isEmpty)
                        Padding(padding: const EdgeInsets.symmetric(horizontal: 18), child: Text('Nobody wrote in the call chat.', style: TextStyle(color: p.textMuted)))
                      else
                        for (final m in d.messages)
                          ListTile(
                            dense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 18),
                            title: Text(m.senderId == me ? 'You' : (m.senderName.isEmpty ? 'Member' : m.senderName), style: TextStyle(color: p.textMuted, fontSize: 12.5, fontWeight: FontWeight.w700)),
                            subtitle: Text(m.text, style: TextStyle(color: p.textStrong, fontSize: 14.5)),
                            trailing: Text(_hhmm(m.createdAt), style: TextStyle(color: p.textMuted, fontSize: 11.5)),
                          ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A strip above a chat's messages while a call is running in it: "Call in progress, Join".
class ActiveCallBanner extends ConsumerWidget {
  const ActiveCallBanner({super.key, required this.chatId});

  final String chatId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final active = ref.watch(activeCallInChatProvider(chatId)).value;
    final inCallId = ref.watch(callProvider.select((s) => s.session?.callId));
    if (active == null || !active.isOpen) return const SizedBox.shrink();
    final mine = inCallId == active.id;
    final n = active.joined.length;
    return Material(
      color: tint(p.success, 0.14),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 10, 6),
        child: Row(
          children: [
            Icon(active.isVideo ? Icons.videocam : Icons.call, size: 18, color: p.success),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                mine ? 'You are in this call' : '${active.isVideo ? 'Video' : 'Voice'} call in progress${n > 0 ? ', ${n == 1 ? '1 in the call' : '$n in the call'}' : ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w700, color: p.textStrong, fontSize: 13.5),
              ),
            ),
            FilledButton(
              onPressed: () {
                final ctl = ref.read(callProvider.notifier);
                if (mine) {
                  ctl.setExpanded(true);
                } else {
                  ctl.joinCall(active.id);
                }
              },
              child: Text(mine ? 'Open' : 'Join'),
            ),
          ],
        ),
      ),
    );
  }
}
