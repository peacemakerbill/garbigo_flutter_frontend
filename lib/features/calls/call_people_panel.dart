import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:garbigo_frontend/features/calls/call_controller.dart';
import 'package:garbigo_frontend/features/calls/call_models.dart';
import 'package:garbigo_frontend/features/calls/call_ui.dart';
import 'package:garbigo_frontend/features/calls/call_widgets.dart';
import 'package:garbigo_frontend/features/messenger/people_picker.dart';

/// Opens the people picker to add more people to the running call. They ring straight away.
Future<void> addPeopleToCall(BuildContext context, CallSession session) async {
  final already = session.call.people.where((p) => p.state == PersonState.joined || p.state == PersonState.invited).map((p) => p.userId).toSet();
  final picked = await pickPeople(context, title: 'Add people to the call', action: 'Call', exclude: already);
  if (picked == null || picked.isEmpty) return;
  try {
    await session.invite(picked.map((p) => p.id).toList());
    if (context.mounted) callToast(context, picked.length == 1 ? 'Calling 1 person' : 'Calling ${picked.length} people');
  } catch (e) {
    if (context.mounted) callError(context, e);
  }
}

/// Who is in the call, who is ringing, and what a host can do about it.
class CallPeoplePanel extends StatelessWidget {
  const CallPeoplePanel({super.key, required this.session, required this.onClose});

  final CallSession session;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) => _build(context),
    );
  }

  Future<void> _run(BuildContext context, Future<void> Function() job, {String? done}) async {
    try {
      await job();
      if (done != null && context.mounted) callToast(context, done);
    } catch (e) {
      if (context.mounted) callError(context, e);
    }
  }

  Widget _build(BuildContext context) {
    final s = session;
    final call = s.call;
    final tiles = s.tiles().where((t) => !t.isScreen).toList();
    final inCall = tiles.where((t) => t.status == null).toList();
    final ringing = tiles.where((t) => t.status != null).toList();
    // People with a raised hand come first, so a host sees who wants to speak.
    inCall.sort((a, b) {
      if (a.isLocal != b.isLocal) return a.isLocal ? -1 : 1;
      if (a.handUp != b.handUp) return a.handUp ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    final manager = s.isManager;

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 6, 6),
          child: Row(
            children: <Widget>[
              const Text('People', style: TextStyle(color: CallColors.text, fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                decoration: BoxDecoration(color: CallColors.control, borderRadius: BorderRadius.circular(10)),
                child: Text('${inCall.length}', style: const TextStyle(color: CallColors.muted, fontSize: 12.5, fontWeight: FontWeight.w800)),
              ),
              const Spacer(),
              IconButton(tooltip: 'Close', icon: const Icon(Icons.close_rounded, color: CallColors.text), onPressed: onClose),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
          child: _actions(<_PanelAction>[
            _PanelAction(Icons.person_add_alt_1_rounded, 'Add people', () => addPeopleToCall(context, s)),
            if (call.linkUrl != null)
              _PanelAction(Icons.link_rounded, 'Copy link', () async {
                await Clipboard.setData(ClipboardData(text: call.linkUrl!));
                if (context.mounted) callToast(context, 'Call link copied');
              }),
            if (manager && call.isGroupLike) _PanelAction(Icons.mic_off_rounded, 'Mute everyone', () => _run(context, s.muteAll, done: 'Everyone is muted')),
            if (manager)
              _PanelAction(
                call.locked ? Icons.lock_rounded : Icons.lock_open_rounded,
                call.locked ? 'Unlock call' : 'Lock call',
                () => _run(context, () => s.setLocked(!call.locked)),
                active: call.locked,
              ),
          ]),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
            children: <Widget>[
              if (inCall.isNotEmpty)
                const Padding(
                  padding: EdgeInsets.fromLTRB(10, 2, 10, 4),
                  child: Text('In the call', style: TextStyle(color: CallColors.muted, fontSize: 12.5, fontWeight: FontWeight.w700)),
                ),
              for (final t in inCall) _row(context, t, manager),
              if (ringing.isNotEmpty) ...<Widget>[
                const Padding(
                  padding: EdgeInsets.fromLTRB(10, 16, 10, 4),
                  child: Text('Ringing', style: TextStyle(color: CallColors.muted, fontSize: 12.5, fontWeight: FontWeight.w700)),
                ),
                for (final t in ringing) _row(context, t, manager),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// The things anyone can do, as equal tiles two to a row. A last tile on its own takes the full width.
  Widget _actions(List<_PanelAction> actions) {
    return LayoutBuilder(
      builder: (context, box) {
        const gap = 8.0;
        final half = (box.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: <Widget>[
            for (var i = 0; i < actions.length; i++)
              SizedBox(
                width: actions.length.isOdd && i == actions.length - 1 ? box.maxWidth : half,
                child: _tile(actions[i]),
              ),
          ],
        );
      },
    );
  }

  Widget _tile(_PanelAction a) {
    final accent = a.active ? CallColors.speaking : CallColors.text;
    final shape = BorderRadius.circular(14);
    return Material(
      color: a.active ? CallColors.speaking.withValues(alpha: 0.14) : CallColors.control,
      borderRadius: shape,
      child: InkWell(
        borderRadius: shape,
        onTap: a.onTap,
        child: Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: shape,
            border: Border.all(color: a.active ? CallColors.speaking.withValues(alpha: 0.5) : Colors.white.withValues(alpha: 0.06)),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.08)),
                child: Icon(a.icon, size: 18, color: accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(a.label, maxLines: 1, style: const TextStyle(color: CallColors.text, fontWeight: FontWeight.w700, fontSize: 13.5)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, CallTile t, bool manager) {
    final s = session;
    final role = s.call.roleOf(t.userId);
    final ringing = t.status != null;
    final canManage = manager && !t.isLocal && !ringing;
    final roleText = role == CallRole.host ? 'Host' : (role == CallRole.cohost ? 'Co-host' : null);
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      leading: CallAvatar(initials: initialsOf(t.name), imageUrl: t.picture, size: 38),
      title: Text(t.isLocal ? 'You' : t.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: CallColors.text, fontWeight: FontWeight.w700, fontSize: 14.5)),
      subtitle: ringing
          ? const Text('Ringing', style: TextStyle(color: CallColors.muted, fontSize: 12))
          : (roleText == null ? null : Text(roleText, style: const TextStyle(color: CallColors.speaking, fontSize: 12, fontWeight: FontWeight.w700))),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (t.handUp) const Padding(padding: EdgeInsets.only(right: 6), child: Icon(Icons.back_hand_rounded, size: 18, color: CallColors.hand)),
          if (!ringing) Icon(t.micOff ? Icons.mic_off_rounded : Icons.mic_rounded, size: 18, color: t.micOff ? CallColors.muted : CallColors.speaking),
          if (canManage || ringing && manager)
            PopupMenuButton<String>(
              tooltip: 'Options',
              color: CallColors.control,
              icon: const Icon(Icons.more_vert_rounded, color: CallColors.text, size: 20),
              onSelected: (v) {
                switch (v) {
                  case 'mute':
                    _run(context, () => s.muteOther(t.userId), done: 'Muted ${t.name}');
                    break;
                  case 'cohost':
                    _run(context, () => s.setRole(t.userId, CallRole.cohost));
                    break;
                  case 'member':
                    _run(context, () => s.setRole(t.userId, CallRole.member));
                    break;
                  case 'host':
                    _run(context, () => s.setRole(t.userId, CallRole.host), done: '${t.name} is now the host');
                    break;
                  case 'remove':
                    _run(context, () => s.removeOther(t.userId));
                    break;
                }
              },
              itemBuilder: (ctx) => <PopupMenuEntry<String>>[
                if (!ringing && !t.micOff) _item('mute', Icons.mic_off_rounded, 'Mute'),
                if (!ringing && role == CallRole.member) _item('cohost', Icons.shield_outlined, 'Make co-host'),
                if (!ringing && role == CallRole.cohost) _item('member', Icons.person_outline_rounded, 'Remove co-host'),
                if (!ringing && s.call.roleOf(s.meId) == CallRole.host) _item('host', Icons.workspace_premium_outlined, 'Make host'),
                _item('remove', Icons.person_remove_alt_1_rounded, ringing ? 'Cancel call' : 'Remove from call', danger: true),
              ],
            ),
        ],
      ),
    );
  }

  PopupMenuItem<String> _item(String value, IconData icon, String label, {bool danger = false}) {
    final color = danger ? CallColors.danger : CallColors.text;
    return PopupMenuItem<String>(
      value: value,
      child: Row(children: <Widget>[Icon(icon, size: 18, color: color), const SizedBox(width: 10), Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600))]),
    );
  }
}

/// One button of the row of actions at the top of the people panel.
class _PanelAction {
  const _PanelAction(this.icon, this.label, this.onTap, {this.active = false});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;
}
