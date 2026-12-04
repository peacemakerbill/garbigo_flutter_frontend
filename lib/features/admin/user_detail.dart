import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/features/admin/admin_widgets.dart' show Pill;
import 'package:garbigo_frontend/features/admin/user_dialogs.dart';
import 'package:garbigo_frontend/features/admin/user_models.dart';
import 'package:garbigo_frontend/features/messenger/chat_launcher.dart';
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';

/// Opens one account with its sessions and recent activity. [onChanged] runs after anything is changed so the list
/// behind it can refresh.
Future<void> showAccountDetail(
  BuildContext context, {
  required Account account,
  required bool isSelf,
  required VoidCallback onChanged,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780, maxHeight: 760),
        child: _AccountDetail(account: account, isSelf: isSelf, onChanged: onChanged),
      ),
    ),
  );
}

class _AccountDetail extends ConsumerStatefulWidget {
  const _AccountDetail({required this.account, required this.isSelf, required this.onChanged});

  final Account account;
  final bool isSelf;
  final VoidCallback onChanged;

  @override
  ConsumerState<_AccountDetail> createState() => _AccountDetailState();
}

class _AccountDetailState extends ConsumerState<_AccountDetail> {
  late Account _account = widget.account;
  List<Json> _sessions = const [];
  List<Json> _events = const [];
  int _liveSessions = 0;
  DateTime? _lastSeen;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final body = await sendRequest(ref.read(rootDioProvider), 'GET', '/users/${_account.id}');
      final data = asJson(body);
      if (!mounted) return;
      setState(() {
        if (data['user'] is Map) _account = Account(Json.from(data['user'] as Map));
        _sessions = _list(data['sessions']);
        _events = _list(data['events']);
        _liveSessions = (data['activeSessions'] as num?)?.toInt() ?? _sessions.length;
        _lastSeen = DateTime.tryParse((data['lastSeenAt'] ?? '').toString())?.toLocal();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = failureMessage(e);
      });
    }
  }

  List<Json> _list(dynamic value) =>
      value is List ? value.whereType<Map>().map((row) => Json.from(row)).toList() : const [];

  Future<void> _apply(AccountAction action) async {
    final ok = await confirmAction(
      context,
      title: action.label,
      message: action.confirm,
      confirmLabel: action.label,
      danger: action.danger,
    );
    if (!ok || !mounted) return;
    try {
      await sendRequest(ref.read(rootDioProvider), 'PUT', '/users/${_account.id}/${action.code}');
      Helpers.showToast(action.done);
      widget.onChanged();
      await _load();
    } catch (e) {
      Helpers.showToast(failureMessage(e), isError: true);
    }
  }

  Future<void> _signOutEverywhere() async {
    final ok = await confirmAction(
      context,
      title: 'Sign out everywhere',
      message: 'End every session for ${_account.name}? They will need to sign in again.',
      confirmLabel: 'Sign out everywhere',
      danger: true,
    );
    if (!ok || !mounted) return;
    try {
      await sendRequest(ref.read(rootDioProvider), 'POST', '/security/admin/users/${_account.id}/revoke-sessions');
      Helpers.showToast('Sessions ended');
      await _load();
    } catch (e) {
      Helpers.showToast(failureMessage(e), isError: true);
    }
  }

  Future<void> _edit() async {
    if (await showEditAccount(context, _account) && mounted) {
      widget.onChanged();
      await _load();
    }
  }

  Future<void> _role() async {
    if (await showChangeRole(context, ref, _account) && mounted) {
      widget.onChanged();
      await _load();
    }
  }

  Future<void> _delete() async {
    final ok = await confirmAction(
      context,
      title: 'Delete account',
      message: 'Delete ${_account.name} for good? This cannot be undone. Archiving keeps the history and is usually safer.',
      confirmLabel: 'Delete',
      danger: true,
    );
    if (!ok || !mounted) return;
    try {
      await sendRequest(ref.read(rootDioProvider), 'DELETE', '/users/${_account.id}');
      Helpers.showToast('Account deleted');
      widget.onChanged();
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      Helpers.showToast(failureMessage(e), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final a = _account;
    final actions = a.actions(isSelf: widget.isSelf);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 8, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: p.primarySoft,
                foregroundImage: a.picture.isNotEmpty ? NetworkImage(a.picture) : null,
                onForegroundImageError: a.picture.isNotEmpty ? (_, __) {} : null,
                child: Text(a.initial, style: TextStyle(color: p.primary, fontWeight: FontWeight.w700, fontSize: 22)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      a.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.textStrong,
                        fontFamily: p.displayFont,
                        fontWeight: FontWeight.w700,
                        fontSize: 21,
                      ),
                    ),
                    if (a.username.isNotEmpty)
                      Text('@${a.username}', style: TextStyle(color: p.textMuted, fontSize: 13)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        Pill(roleLabel(a.role), color: roleColor(p, a.role)),
                        Pill(a.verified ? 'Verified' : 'Not verified', color: a.verified ? p.success : p.warning),
                        Pill(a.state, color: a.archived ? p.textMuted : (a.active ? p.success : p.danger)),
                        if (widget.isSelf) Pill('You', color: p.secondary),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close, color: p.textMuted),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: p.outline),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: InfoBanner(message: _error!, icon: Icons.error_outline, tone: p.danger),
                  ),
                if (a.archived)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: InfoBanner(
                      message: 'This account is archived. It is hidden from normal lists and cannot sign in.',
                      icon: Icons.inventory_2_outlined,
                    ),
                  )
                else if (!a.verified)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: InfoBanner(
                      message: 'This account is not verified yet, so the person cannot sign in.',
                      icon: Icons.info_outline,
                    ),
                  )
                else if (!a.active)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: InfoBanner(
                      message: 'This account is switched off. The person cannot sign in until it is switched on.',
                      icon: Icons.pause_circle_outline,
                    ),
                  ),
                const SectionLabel('Account'),
                _fact(context, 'Email', a.email),
                _fact(context, 'Phone', a.phone),
                _fact(context, 'Home address', a.address),
                _fact(context, 'Joined', a.joined == null ? '' : formatWhen(a.joined!.toLocal())),
                _fact(context, 'Last seen', _lastSeen == null ? 'Not signed in now' : formatWhen(_lastSeen)),
                _fact(context, 'Waste preferences', a.wastePreferences),
                _fact(context, 'Collection schedule', a.collectionSchedule),
                const SizedBox(height: 8),
                const SectionLabel('What you can do'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final action in actions)
                      OutlinedButton.icon(
                        onPressed: () => _apply(action),
                        icon: Icon(action.icon, size: 18, color: action.danger ? p.danger : p.primary),
                        label: Text(action.label, style: TextStyle(color: action.danger ? p.danger : p.textStrong)),
                        style: OutlinedButton.styleFrom(side: BorderSide(color: p.outline)),
                      ),
                    OutlinedButton.icon(
                      onPressed: _edit,
                      icon: Icon(Icons.edit_outlined, size: 18, color: p.primary),
                      label: Text('Edit details', style: TextStyle(color: p.textStrong)),
                      style: OutlinedButton.styleFrom(side: BorderSide(color: p.outline)),
                    ),
                    if (!widget.isSelf)
                      OutlinedButton.icon(
                        onPressed: _role,
                        icon: Icon(Icons.badge_outlined, size: 18, color: p.primary),
                        label: Text('Change role', style: TextStyle(color: p.textStrong)),
                        style: OutlinedButton.styleFrom(side: BorderSide(color: p.outline)),
                      ),
                    if (!widget.isSelf)
                      OutlinedButton.icon(
                        onPressed: () => openChatWith(context, ref, userId: a.id, title: a.name),
                        icon: Icon(Icons.chat_bubble_outline, size: 18, color: p.primary),
                        label: Text('Message', style: TextStyle(color: p.textStrong)),
                        style: OutlinedButton.styleFrom(side: BorderSide(color: p.outline)),
                      ),
                    if (_liveSessions > 0)
                      OutlinedButton.icon(
                        onPressed: _signOutEverywhere,
                        icon: Icon(Icons.devices_other_outlined, size: 18, color: p.danger),
                        label: Text('Sign out everywhere', style: TextStyle(color: p.danger)),
                        style: OutlinedButton.styleFrom(side: BorderSide(color: p.outline)),
                      ),
                    if (!widget.isSelf)
                      OutlinedButton.icon(
                        onPressed: _delete,
                        icon: Icon(Icons.delete_outline, size: 18, color: p.danger),
                        label: Text('Delete', style: TextStyle(color: p.danger)),
                        style: OutlinedButton.styleFrom(side: BorderSide(color: p.outline)),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                SectionLabel('Signed in on', trailing: Text('$_liveSessions live', style: TextStyle(color: p.textMuted, fontSize: 12.5))),
                if (_loading)
                  const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator()))
                else if (_sessions.isEmpty)
                  Text('No live sessions.', style: TextStyle(color: p.textMuted))
                else
                  for (final s in _sessions) _sessionRow(context, s),
                const SizedBox(height: 18),
                const SectionLabel('Recent activity'),
                if (_loading)
                  const SizedBox.shrink()
                else if (_events.isEmpty)
                  Text('Nothing recorded yet.', style: TextStyle(color: p.textMuted))
                else
                  for (final e in _events) _eventRow(context, e),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _fact(BuildContext context, String label, String value) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 150, child: Text(label, style: TextStyle(color: p.textMuted, fontSize: 13))),
          Expanded(
            child: Text(
              value.isEmpty ? 'Not added' : value,
              style: TextStyle(
                color: value.isEmpty ? p.textMuted : p.textStrong,
                fontWeight: FontWeight.w600,
                fontSize: 13.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sessionRow(BuildContext context, Json s) {
    final p = context.palette;
    final label = (s['deviceLabel'] ?? 'Unknown device').toString();
    final where = [s['location'], s['ip']].where((v) => v != null && v.toString().isNotEmpty).join('  ');
    final seen = DateTime.tryParse((s['lastSeenAt'] ?? '').toString())?.toLocal();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(Icons.devices_outlined, size: 20, color: p.textMuted),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w600, fontSize: 13.5)),
                Text(
                  [if (where.isNotEmpty) where, if (s['signInMethod'] != null) 'via ${s['signInMethod']}'].join(', '),
                  style: TextStyle(color: p.textMuted, fontSize: 12),
                ),
              ],
            ),
          ),
          Text(seen == null ? '' : formatWhen(seen), style: TextStyle(color: p.textMuted, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _eventRow(BuildContext context, Json e) {
    final p = context.palette;
    final at = DateTime.tryParse((e['occurredAt'] ?? '').toString())?.toLocal();
    final detail = eventDetail((e['detail'] ?? '').toString());
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.history, size: 19, color: p.textMuted),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  eventLabel((e['type'] ?? '').toString()),
                  style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w600, fontSize: 13.5),
                ),
                if (detail.isNotEmpty) Text(detail, style: TextStyle(color: p.textMuted, fontSize: 12)),
              ],
            ),
          ),
          Text(at == null ? '' : formatWhen(at), style: TextStyle(color: p.textMuted, fontSize: 12)),
        ],
      ),
    );
  }
}
