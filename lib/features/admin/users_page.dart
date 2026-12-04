import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/export/export_dialog.dart';
import 'package:garbigo_frontend/core/export/export_models.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/core/widgets/panel.dart';
import 'package:garbigo_frontend/features/admin/admin_widgets.dart' show Pill;
import 'package:garbigo_frontend/features/admin/user_detail.dart';
import 'package:garbigo_frontend/features/admin/user_dialogs.dart';
import 'package:garbigo_frontend/features/admin/user_models.dart';
import 'package:garbigo_frontend/features/applications/file_save.dart';
import 'package:garbigo_frontend/features/auth/providers/user_provider.dart';
import 'package:garbigo_frontend/features/messenger/chat_launcher.dart';
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';

enum _Chip {
  all('Everyone'),
  active('Active'),
  unverified('Not verified'),
  off('Switched off'),
  archived('Archived');

  const _Chip(this.label);

  final String label;
}

enum _Sort {
  newest('Newest first'),
  oldest('Oldest first'),
  name('Name'),
  role('Role');

  const _Sort(this.label);

  final String label;
}

/// Administrator user management. It shows who is on the platform and what needs attention, finds people fast, and
/// offers only the actions that make sense for each account, one at a time or for a whole selection.
class UsersPage extends ConsumerStatefulWidget {
  const UsersPage({super.key});

  @override
  ConsumerState<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends ConsumerState<UsersPage> {
  final TextEditingController _search = TextEditingController();
  Timer? _debounce;

  List<Account> _rows = const [];
  Json _overview = const {};
  _Chip _chip = _Chip.all;
  _Sort _sort = _Sort.newest;
  String? _role;
  final Set<String> _selected = <String>{};
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  String? get _selfId => ref.read(userProvider).user?.id;

  Map<String, dynamic> _query() {
    final q = <String, dynamic>{'search': _search.text.trim(), 'role': _role};
    switch (_chip) {
      case _Chip.all:
        break;
      case _Chip.active:
        q['active'] = true;
        q['archived'] = false;
      case _Chip.unverified:
        q['verified'] = false;
        q['archived'] = false;
      case _Chip.off:
        q['active'] = false;
        q['archived'] = false;
      case _Chip.archived:
        q['archived'] = true;
    }
    return q;
  }

  Future<void> _reload() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final dio = ref.read(rootDioProvider);
      final results = await Future.wait<dynamic>([
        sendRequest(dio, 'GET', '/users', query: _query()),
        sendRequest(dio, 'GET', '/users/admin/overview').catchError((_) => <String, dynamic>{}),
      ]);
      if (!mounted) return;
      final rows = extractItems(results[0]).map(Account.new).toList();
      setState(() {
        _rows = rows;
        _overview = asJson(results[1]);
        _selected.removeWhere((id) => !rows.any((r) => r.id == id));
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

  void _searchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _reload);
  }

  List<Account> get _sorted {
    final list = [..._rows];
    switch (_sort) {
      case _Sort.newest:
        list.sort((a, b) => (b.joined ?? DateTime(1970)).compareTo(a.joined ?? DateTime(1970)));
      case _Sort.oldest:
        list.sort((a, b) => (a.joined ?? DateTime(1970)).compareTo(b.joined ?? DateTime(1970)));
      case _Sort.name:
        list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      case _Sort.role:
        list.sort((a, b) {
          final byRole = a.role.compareTo(b.role);
          return byRole != 0 ? byRole : a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
    }
    return list;
  }

  num _count(String key) => (_overview[key] as num?) ?? 0;

  Map<String, num> get _byRole {
    final raw = _overview['byRole'];
    if (raw is! Map) return const {};
    return raw.map((key, value) => MapEntry(key.toString().toUpperCase(), (value as num?) ?? 0));
  }

  void _pickChip(_Chip chip) {
    if (_chip == chip) return;
    setState(() {
      _chip = chip;
      _selected.clear();
    });
    _reload();
  }

  void _pickRole(String? role) {
    setState(() {
      _role = _role == role ? null : role;
      _selected.clear();
    });
    _reload();
  }

  Future<void> _run(Account account, AccountAction action) async {
    final ok = await confirmAction(
      context,
      title: action.label,
      message: '${account.name}: ${action.confirm}',
      confirmLabel: action.label,
      danger: action.danger,
    );
    if (!ok || !mounted) return;
    try {
      await sendRequest(ref.read(rootDioProvider), 'PUT', '/users/${account.id}/${action.code}');
      Helpers.showToast(action.done);
      await _reload();
    } catch (e) {
      Helpers.showToast(failureMessage(e), isError: true);
    }
  }

  Future<void> _bulk(AccountAction action) async {
    final self = _selfId;
    final targets = _rows
        .where((r) => _selected.contains(r.id) && r.actions(isSelf: r.id == self).contains(action))
        .toList();
    if (targets.isEmpty) {
      Helpers.showToast('${action.label} does not apply to the selected accounts');
      return;
    }
    final skipped = _selected.length - targets.length;
    final ok = await confirmAction(
      context,
      title: '${action.label} for ${targets.length} ${targets.length == 1 ? 'account' : 'accounts'}',
      message: '${action.confirm}${skipped > 0 ? '\n\n$skipped selected ${skipped == 1 ? 'account does' : 'accounts do'} not need this and will be left alone.' : ''}',
      confirmLabel: action.label,
      danger: action.danger,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      final body = await sendRequest(ref.read(rootDioProvider), 'POST', '/users/bulk', body: {
        'action': action.code,
        'ids': targets.map((t) => t.id).toList(),
      });
      if (!mounted) return;
      final result = asJson(body);
      setState(() => _selected.clear());
      await _reload();
      if (!mounted) return;
      if ((result['failed'] as num? ?? 0) > 0) {
        await showBulkResult(context, result, {for (final t in targets) t.id: t});
      } else {
        Helpers.showToast('${action.done}: ${result['succeeded']} ${(result['succeeded'] as num?) == 1 ? 'account' : 'accounts'}');
      }
    } catch (e) {
      Helpers.showToast(failureMessage(e), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create() async {
    if (await showCreateAccount(context)) await _reload();
  }

  Future<void> _edit(Account account) async {
    if (await showEditAccount(context, account)) await _reload();
  }

  Future<void> _changeRole(Account account) async {
    if (await showChangeRole(context, ref, account)) await _reload();
  }

  Future<void> _open(Account account) {
    return showAccountDetail(
      context,
      account: account,
      isSelf: account.id == _selfId,
      onChanged: _reload,
    );
  }

  ExportTable _exportTable() {
    final rows = _sorted;
    return ExportTable(
      title: 'People',
      subtitle: _search.text.trim().isEmpty ? 'Everyone on the platform' : 'Search: ${_search.text.trim()}',
      fileStem: 'garbigo-people',
      columns: const [
        ExportColumn('name', 'Name'),
        ExportColumn('username', 'Username'),
        ExportColumn('email', 'Email'),
        ExportColumn('phone', 'Phone'),
        ExportColumn('role', 'Role'),
        ExportColumn('verified', 'Verified'),
        ExportColumn('state', 'State'),
        ExportColumn('joined', 'Joined'),
      ],
      rows: [
        for (final a in rows)
          [
            ExportCell(a.name),
            ExportCell(a.username),
            ExportCell(a.email),
            ExportCell(a.phone),
            ExportCell(roleLabel(a.role)),
            ExportCell(a.verified ? 'Yes' : 'No'),
            ExportCell(a.state),
            ExportCell(a.joined == null ? '' : a.joined!.toIso8601String().substring(0, 10)),
          ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final rows = _sorted;
    final self = _selfId;
    final allSelected = rows.isNotEmpty && rows.every((r) => _selected.contains(r.id));
    final selectedRows = rows.where((r) => _selected.contains(r.id)).toList();
    final bulkActions = [
      for (final action in AccountAction.values)
        if (selectedRows.any((r) => r.actions(isSelf: r.id == self).contains(action))) action,
    ];

    return RefreshIndicator(
      color: p.primary,
      onRefresh: _reload,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 48),
        children: [
          Row(
            children: [
              const Expanded(
                child: PanelTitle(
                  title: 'People',
                  subtitle: 'Everyone on the platform. Open an account to see its sessions and activity.',
                ),
              ),
              ExportButton(compact: true, label: 'Export people', tableBuilder: _exportTable),
              IconButton(
                tooltip: 'Refresh',
                onPressed: _loading ? null : _reload,
                icon: Icon(Icons.refresh, color: p.textStrong),
              ),
              const SizedBox(width: 4),
              FilledButton.icon(
                onPressed: _create,
                icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                label: const Text('New account'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          AdaptiveGrid(
            minTileWidth: 170,
            children: [
              _tile('People', _count('total'), Icons.groups_outlined, p.primary, 'Everyone', _Chip.all),
              _tile('Active', _count('active'), Icons.check_circle_outline, p.success, 'Can sign in', _Chip.active),
              _tile('Not verified', _count('unverified'), Icons.gpp_maybe_outlined, p.warning, 'Need a look', _Chip.unverified),
              _tile('Switched off', _count('inactive'), Icons.pause_circle_outline, p.danger, 'Cannot sign in', _Chip.off),
              _tile('Archived', _count('archived'), Icons.inventory_2_outlined, p.textMuted, 'Hidden', _Chip.archived),
              _joinedTile(),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final chip in _Chip.values)
                ChoiceChip(
                  label: Text(chip.label),
                  selected: _chip == chip,
                  showCheckmark: false,
                  onSelected: (_) => _pickChip(chip),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final role in accountRoles)
                FilterChip(
                  avatar: CircleAvatar(
                    radius: 5,
                    backgroundColor: roleColor(p, role),
                  ),
                  label: Text('${roleLabel(role)}  ${_byRole[role]?.toInt() ?? 0}'),
                  selected: _role == role,
                  showCheckmark: false,
                  onSelected: (_) => _pickRole(role),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  onChanged: _searchChanged,
                  decoration: InputDecoration(
                    hintText: 'Search by name, username, email or phone',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear',
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              _search.clear();
                              _reload();
                            },
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              PopupMenuButton<_Sort>(
                tooltip: 'Sort',
                initialValue: _sort,
                onSelected: (value) => setState(() => _sort = value),
                itemBuilder: (_) => [
                  for (final sort in _Sort.values) PopupMenuItem(value: sort, child: Text(sort.label)),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                  decoration: BoxDecoration(
                    border: Border.all(color: p.outline),
                    borderRadius: BorderRadius.circular((p.radius * 0.6).clamp(3.0, 12.0).toDouble()),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.sort, size: 18, color: p.textMuted),
                      const SizedBox(width: 6),
                      Text(_sort.label, style: TextStyle(color: p.textStrong, fontSize: 13.5)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_selected.isNotEmpty) _bulkBar(context, bulkActions),
          if (_selected.isNotEmpty) const SizedBox(height: 12),
          if (_loading && _rows.isEmpty)
            const LoadingPane()
          else if (_error != null && _rows.isEmpty)
            ErrorPane(message: _error!, onRetry: _reload)
          else if (rows.isEmpty)
            const EmptyPane(
              title: 'Nobody matches',
              message: 'Try a different search or clear a filter.',
              icon: Icons.person_search_outlined,
            )
          else
            Panel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _headerRow(context, rows.length, allSelected, rows),
                  for (var i = 0; i < rows.length; i++) ...[
                    Divider(height: 1, color: p.outline),
                    _AccountTile(
                      account: rows[i],
                      isSelf: rows[i].id == self,
                      selected: _selected.contains(rows[i].id),
                      onSelect: (on) => setState(() => on ? _selected.add(rows[i].id) : _selected.remove(rows[i].id)),
                      onOpen: () => _open(rows[i]),
                      onAction: (action) => _run(rows[i], action),
                      onEdit: () => _edit(rows[i]),
                      onRole: () => _changeRole(rows[i]),
                      onMessage: () => openChatWith(context, ref, userId: rows[i].id, title: rows[i].name),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _tile(String label, num value, IconData icon, Color tone, String caption, _Chip target) {
    return InkWell(
      borderRadius: BorderRadius.circular(context.palette.radius),
      onTap: () => _pickChip(target),
      child: StatTile(label: label, value: '${value.toInt()}', icon: icon, tone: tone, caption: caption),
    );
  }

  Widget _joinedTile() {
    final p = context.palette;
    final last30 = _count('joinedLast30Days').toInt();
    final before = _count('joinedPrevious30Days').toInt();
    final delta = last30 - before;
    final caption = before == 0 && last30 == 0
        ? 'No new sign ups'
        : '${delta >= 0 ? '+' : ''}$delta on the 30 days before';
    return StatTile(
      label: 'New in 30 days',
      value: '$last30',
      icon: Icons.trending_up,
      tone: delta >= 0 ? p.success : p.warning,
      caption: caption,
    );
  }

  Widget _headerRow(BuildContext context, int count, bool allSelected, List<Account> rows) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 16, 4),
      child: Row(
        children: [
          Checkbox(
            value: allSelected,
            onChanged: (on) => setState(() {
              if (on == true) {
                _selected.addAll(rows.map((r) => r.id));
              } else {
                _selected.clear();
              }
            }),
          ),
          Text(
            '$count ${count == 1 ? 'account' : 'accounts'}',
            style: TextStyle(color: p.textMuted, fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const Spacer(),
          if (_loading) const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
        ],
      ),
    );
  }

  Widget _bulkBar(BuildContext context, List<AccountAction> actions) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      decoration: BoxDecoration(
        color: p.primarySoft,
        borderRadius: BorderRadius.circular((p.radius * 0.7).clamp(3.0, 14.0).toDouble()),
        border: Border.all(color: p.primary),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            '${_selected.length} selected',
            style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700),
          ),
          for (final action in actions)
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _bulk(action),
              icon: Icon(action.icon, size: 17, color: action.danger ? p.danger : p.primary),
              label: Text(action.label, style: TextStyle(color: action.danger ? p.danger : p.textStrong)),
              style: OutlinedButton.styleFrom(side: BorderSide(color: p.outline), backgroundColor: p.surface),
            ),
          TextButton(
            onPressed: () => setState(_selected.clear),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
  }
}

class _AccountTile extends StatelessWidget {
  const _AccountTile({
    required this.account,
    required this.isSelf,
    required this.selected,
    required this.onSelect,
    required this.onOpen,
    required this.onAction,
    required this.onEdit,
    required this.onRole,
    required this.onMessage,
  });

  final Account account;
  final bool isSelf;
  final bool selected;
  final ValueChanged<bool> onSelect;
  final VoidCallback onOpen;
  final ValueChanged<AccountAction> onAction;
  final VoidCallback onEdit;
  final VoidCallback onRole;
  final VoidCallback onMessage;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final a = account;
    final actions = a.actions(isSelf: isSelf);
    final wide = MediaQuery.of(context).size.width >= 900;
    final pills = Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        Pill(roleLabel(a.role), color: roleColor(p, a.role)),
        Pill(a.verified ? 'Verified' : 'Not verified', color: a.verified ? p.success : p.warning),
        Pill(a.state, color: a.archived ? p.textMuted : (a.active ? p.success : p.danger)),
        if (isSelf) Pill('You', color: p.secondary),
      ],
    );
    return Material(
      color: selected ? p.primarySoft : Colors.transparent,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Checkbox(value: selected, onChanged: (on) => onSelect(on ?? false)),
              CircleAvatar(
                radius: 21,
                backgroundColor: p.primarySoft,
                foregroundImage: a.picture.isNotEmpty ? NetworkImage(a.picture) : null,
                onForegroundImageError: a.picture.isNotEmpty ? (_, __) {} : null,
                child: Text(a.initial, style: TextStyle(color: p.primary, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: wide ? 3 : 1,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      a.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700, fontSize: 14.5),
                    ),
                    Text(
                      [a.email, if (a.phone.isNotEmpty) a.phone].join('  '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.textMuted, fontSize: 12.5),
                    ),
                    if (!wide) ...[const SizedBox(height: 6), pills],
                  ],
                ),
              ),
              if (wide) ...[
                Expanded(flex: 3, child: pills),
                SizedBox(
                  width: 110,
                  child: Text(
                    a.joined == null ? '' : _day(a.joined!.toLocal()),
                    style: TextStyle(color: p.textMuted, fontSize: 12.5),
                  ),
                ),
              ],
              PopupMenuButton<String>(
                tooltip: 'Actions',
                icon: Icon(Icons.more_vert, color: p.textMuted),
                onSelected: (value) {
                  switch (value) {
                    case '_open':
                      onOpen();
                    case '_edit':
                      onEdit();
                    case '_role':
                      onRole();
                    case '_message':
                      onMessage();
                    default:
                      onAction(AccountAction.values.firstWhere((x) => x.code == value));
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: '_open', child: _MenuLine(Icons.open_in_new, 'Open')),
                  const PopupMenuItem(value: '_edit', child: _MenuLine(Icons.edit_outlined, 'Edit details')),
                  if (!isSelf) const PopupMenuItem(value: '_role', child: _MenuLine(Icons.badge_outlined, 'Change role')),
                  if (!isSelf) const PopupMenuItem(value: '_message', child: _MenuLine(Icons.chat_bubble_outline, 'Message')),
                  if (actions.isNotEmpty) const PopupMenuDivider(),
                  for (final action in actions)
                    PopupMenuItem(
                      value: action.code,
                      child: _MenuLine(action.icon, action.label, danger: action.danger),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _day(DateTime value) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${value.day} ${months[value.month - 1]} ${value.year}';
  }
}

class _MenuLine extends StatelessWidget {
  const _MenuLine(this.icon, this.label, {this.danger = false});

  final IconData icon;
  final String label;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      children: [
        Icon(icon, size: 19, color: danger ? p.danger : p.textMuted),
        const SizedBox(width: 12),
        Text(label, style: TextStyle(color: danger ? p.danger : p.textStrong)),
      ],
    );
  }
}
