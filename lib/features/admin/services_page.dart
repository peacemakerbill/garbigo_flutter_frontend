import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/ui/toaster.dart';
import 'package:garbigo_frontend/core/widgets/panel.dart';
import 'package:garbigo_frontend/features/admin/messenger_admin_page.dart';
import 'package:garbigo_frontend/features/auth/providers/user_provider.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';
import 'package:material_ui/material_ui.dart';

// ----------------------------------------------------------------------------------------------------------- models

/// The services whose settings an administrator can change. The id is what the auth service's admin gateway expects.
class PlatformService {
  const PlatformService(this.id, this.name, this.blurb, this.icon);

  final String id;
  final String name;
  final String blurb;
  final IconData icon;
}

const List<PlatformService> platformServices = [
  PlatformService('auth', 'Auth service', 'Sign in, accounts, email and security.', Icons.badge_outlined),
  PlatformService('collection', 'Collection service', 'Pickups, septic services, schedules and collectors.', Icons.local_shipping_outlined),
  PlatformService('messenger', 'Messenger service', 'Chats, calls, statuses, groups and files.', Icons.forum_outlined),
  PlatformService('wallet', 'Wallet service', 'Balances, M-Pesa, cards, PayPal and crypto.', Icons.account_balance_wallet_outlined),
  PlatformService('c2b', 'C2B Hakikisha service', 'M-Pesa name checks and saved accounts.', Icons.verified_user_outlined),
];

class SettingItem {
  const SettingItem({
    required this.key,
    required this.label,
    required this.group,
    required this.kind,
    required this.description,
    required this.envName,
    required this.restart,
    required this.locked,
    required this.secret,
    required this.choices,
    required this.overridden,
    required this.value,
    required this.envValue,
    required this.isSet,
    required this.pendingRestart,
    required this.updatedBy,
    required this.updatedAt,
  });

  factory SettingItem.fromJson(Map<String, dynamic> j) => SettingItem(
        key: (j['key'] ?? '').toString(),
        label: (j['label'] ?? j['key'] ?? '').toString(),
        group: (j['group'] ?? 'General').toString(),
        kind: (j['kind'] ?? 'text').toString(),
        description: (j['description'] ?? '').toString(),
        envName: j['envName']?.toString(),
        restart: j['restart'] == true,
        locked: j['locked'] == true,
        secret: j['secret'] == true,
        choices: ((j['choices'] as List?) ?? const []).map((e) => e.toString()).toList(),
        overridden: j['overridden'] == true,
        value: j['value']?.toString(),
        envValue: j['envValue']?.toString(),
        isSet: j['isSet'] == true,
        pendingRestart: j['pendingRestart'] == true,
        updatedBy: j['updatedBy']?.toString(),
        updatedAt: j['updatedAt']?.toString(),
      );

  final String key;
  final String label;
  final String group;
  final String kind;
  final String description;
  final String? envName;
  final bool restart;
  final bool locked;
  final bool secret;
  final List<String> choices;
  final bool overridden;
  final String? value;
  final String? envValue;
  final bool isSet;
  final bool pendingRestart;
  final String? updatedBy;
  final String? updatedAt;

  bool get isFeature => key.startsWith('feature.');
  bool get isSwitch => kind == 'switch';
  bool get on => (value ?? '').toLowerCase() != 'false';
}

class ServiceSettings {
  const ServiceSettings({
    required this.uptimeSeconds,
    required this.startedAt,
    required this.settings,
    required this.pendingRestart,
    required this.encryptionReady,
  });

  factory ServiceSettings.fromBody(dynamic body) {
    final root = body is Map ? body : const {};
    final data = root['data'] is Map ? root['data'] as Map : root;
    final info = data['service'] is Map ? Map<String, dynamic>.from(data['service'] as Map) : <String, dynamic>{};
    final raw = (data['settings'] as List?) ?? const [];
    return ServiceSettings(
      uptimeSeconds: (info['uptimeSeconds'] as num?)?.toInt() ?? 0,
      startedAt: DateTime.tryParse((info['startedAt'] ?? '').toString()),
      settings: raw.whereType<Map>().map((e) => SettingItem.fromJson(Map<String, dynamic>.from(e))).toList(),
      pendingRestart: ((info['pendingRestart'] as List?) ?? const []).map((e) => e.toString()).toList(),
      encryptionReady: info['encryptionReady'] != false,
    );
  }

  final int uptimeSeconds;
  final DateTime? startedAt;
  final List<SettingItem> settings;
  final List<String> pendingRestart;
  final bool encryptionReady;

  int get changedHere => settings.where((s) => s.overridden).length;
}

/// One service's settings, read through the auth service's admin gateway.
final serviceSettingsProvider = FutureProvider.autoDispose.family<ServiceSettings, String>((ref, id) async {
  final r = await ref.watch(rootDioProvider).get('/admin/services/$id/settings');
  return ServiceSettings.fromBody(r.data);
});

class MailStatus {
  const MailStatus({required this.configured, required this.username, required this.passwordLength, required this.gmail, required this.host});

  factory MailStatus.fromJson(Map<String, dynamic> j) => MailStatus(
        configured: j['configured'] == true,
        username: (j['username'] ?? '').toString(),
        passwordLength: (j['passwordLength'] as num?)?.toInt() ?? 0,
        gmail: j['gmail'] == true,
        host: (j['host'] ?? '').toString(),
      );

  final bool configured;
  final String username;
  final int passwordLength;
  final bool gmail;
  final String host;
}

final mailStatusProvider = FutureProvider.autoDispose<MailStatus>((ref) async {
  final r = await ref.watch(rootDioProvider).get('/admin/mail/status');
  return MailStatus.fromJson(Map<String, dynamic>.from(r.data as Map));
});

String _uptime(int seconds) {
  if (seconds < 60) return '${seconds}s';
  if (seconds < 3600) return '${seconds ~/ 60} min';
  if (seconds < 86400) return '${seconds ~/ 3600} h';
  return '${seconds ~/ 86400} days';
}

String _plural(int n, String one) => n == 1 ? '1 $one' : '$n ${one}s';

// ------------------------------------------------------------------------------------------------------ list page

/// Administrators: every microservice in one place, whether it answers, and a way into its settings.
class ServicesPage extends ConsumerWidget {
  const ServicesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    return RefreshIndicator(
      color: p.primary,
      onRefresh: () async {
        for (final s in platformServices) {
          ref.invalidate(serviceSettingsProvider(s.id));
        }
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
        children: [
          const PanelTitle(
            title: 'Services and settings',
            subtitle: 'Every environment variable of every service. A change applies straight away, with no restart. '
                'The few that cannot are marked.',
          ),
          const SizedBox(height: 14),
          AdaptiveGrid(
            minTileWidth: 340,
            children: [for (final s in platformServices) _ServiceCard(service: s)],
          ),
          const SizedBox(height: 14),
          Text(
            'A value saved here replaces the one in the .env file until you press Use .env. Passwords, keys and tokens are '
            'encrypted when saved and are never shown again. The database address, the shared service key and the token '
            'secret stay in .env, because every service needs them before it can start.',
            style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.45),
          ),
        ],
      ),
    );
  }
}

class _ServiceCard extends ConsumerWidget {
  const _ServiceCard({required this.service});

  final PlatformService service;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final state = ref.watch(serviceSettingsProvider(service.id));
    final (label, color) = state.when(
      loading: () => ('Checking', p.warning),
      error: (e, _) => ('Not reachable', p.danger),
      data: (s) => ('Online', p.success),
    );
    final facts = state.maybeWhen(
      data: (s) => [
        'Up ${_uptime(s.uptimeSeconds)}',
        _plural(s.settings.length, 'setting'),
        if (s.changedHere > 0) '${s.changedHere} changed here',
      ].join('  ·  '),
      error: (e, _) => describeServiceError(e),
      orElse: () => '',
    );
    final pending = state.maybeWhen(data: (s) => s.pendingRestart.length, orElse: () => 0);
    return Panel(
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => service.id == 'messenger' ? const MessengerAdminPage() : ServiceSettingsPage(serviceId: service.id),
      )),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: tint(p.primary, 0.14), borderRadius: BorderRadius.circular(10)),
                child: Icon(service.icon, color: p.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(service.name, style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontWeight: FontWeight.w700, fontSize: 16)),
              ),
              _Tag(label, color),
            ],
          ),
          const SizedBox(height: 8),
          Text(service.blurb, style: TextStyle(color: p.textMuted, height: 1.35)),
          if (facts.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(facts, style: TextStyle(color: p.textStrong, fontSize: 12.5, fontWeight: FontWeight.w700)),
          ],
          if (pending > 0) ...[
            const SizedBox(height: 8),
            _Tag('${_plural(pending, 'change')} waiting for a restart', p.warning),
          ],
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.label, this.color);

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: tint(color, 0.14),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: tint(color, 0.45)),
      ),
      child: Text(label, style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w700)),
    );
  }
}

// ------------------------------------------------------------------------------------------------- settings page

/// The settings of one service. Switches apply as soon as they are flipped.
class ServiceSettingsPage extends ConsumerStatefulWidget {
  const ServiceSettingsPage({super.key, required this.serviceId});

  final String serviceId;

  @override
  ConsumerState<ServiceSettingsPage> createState() => _ServiceSettingsPageState();
}

class _ServiceSettingsPageState extends ConsumerState<ServiceSettingsPage> {
  final TextEditingController _search = TextEditingController();
  String _q = '';
  final Set<String> _busy = {};

  PlatformService get _service => platformServices.firstWhere((s) => s.id == widget.serviceId, orElse: () => platformServices.first);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _reload() {
    ref.invalidate(serviceSettingsProvider(widget.serviceId));
    if (widget.serviceId == 'auth') ref.invalidate(mailStatusProvider);
  }

  String _path(String key) => '/admin/services/${widget.serviceId}/settings/${Uri.encodeComponent(key)}';

  Future<void> _save(SettingItem s, String value) async {
    final r = await ref.read(rootDioProvider).put(_path(s.key), data: {'value': value});
    final data = r.data is Map ? (r.data as Map)['data'] : null;
    final restart = data is Map ? data['restart'] == true : s.restart;
    _reload();
    Toaster.success(restart ? 'Saved. It applies the next time ${_service.name} restarts.' : 'Saved and applied now.');
  }

  Future<void> _toggle(SettingItem s, bool on) async {
    if (_busy.contains(s.key)) return;
    if (!on && s.isFeature) {
      final ok = await _confirm(
        context,
        title: 'Turn off ${s.label}?',
        message: 'People who try it are told it is unavailable. Nothing already saved is lost, and you can turn it back on at any time.',
        confirm: 'Turn off',
      );
      if (!ok || !mounted) return;
    }
    setState(() => _busy.add(s.key));
    try {
      await _save(s, on ? 'true' : 'false');
    } catch (e) {
      Toaster.error(describeServiceError(e));
    } finally {
      if (mounted) setState(() => _busy.remove(s.key));
    }
  }

  Future<void> _edit(SettingItem s) async {
    final value = await showDialog<String>(context: context, builder: (_) => _EditDialog(setting: s, serviceName: _service.name));
    if (value == null || !mounted) return;
    setState(() => _busy.add(s.key));
    try {
      await _save(s, value);
    } catch (e) {
      Toaster.error(describeServiceError(e));
    } finally {
      if (mounted) setState(() => _busy.remove(s.key));
    }
  }

  Future<void> _reset(SettingItem s) async {
    final ok = await _confirm(
      context,
      title: 'Use the .env value?',
      message: 'The value saved here is removed, and ${s.label} goes back to what the .env file says.',
      confirm: 'Use .env',
    );
    if (!ok || !mounted) return;
    setState(() => _busy.add(s.key));
    try {
      await ref.read(rootDioProvider).delete(_path(s.key));
      _reload();
      Toaster.success('Back to the .env value.');
    } catch (e) {
      Toaster.error(describeServiceError(e));
    } finally {
      if (mounted) setState(() => _busy.remove(s.key));
    }
  }

  bool _matches(SettingItem s) {
    final q = _q.trim().toLowerCase();
    if (q.isEmpty) return true;
    return s.label.toLowerCase().contains(q) ||
        s.key.toLowerCase().contains(q) ||
        s.description.toLowerCase().contains(q) ||
        (s.envName ?? '').toLowerCase().contains(q) ||
        s.group.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final state = ref.watch(serviceSettingsProvider(widget.serviceId));
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: state.when(
              skipLoadingOnReload: true,
              loading: () => const LoadingPane(),
              error: (e, _) => Column(
                children: [
                  _header(p, null),
                  ErrorPane(message: describeServiceError(e), onRetry: _reload),
                ],
              ),
              data: (data) {
                final shown = data.settings.where(_matches).toList();
                final groups = <String>[];
                for (final s in shown) {
                  if (!groups.contains(s.group)) groups.add(s.group);
                }
                // Switches first, then email, then the rest in the order the service lists them.
                int rank(String g) => g == 'Features' ? 0 : (g == 'Email' ? 1 : 2);
                groups.sort((a, b) => rank(a).compareTo(rank(b)));
                return RefreshIndicator(
                  color: p.primary,
                  onRefresh: () async {
                    _reload();
                    await ref.read(serviceSettingsProvider(widget.serviceId).future);
                  },
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                    children: [
                      _header(p, data),
                      const SizedBox(height: 12),
                      if (!data.encryptionReady)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Panel(
                            color: tint(p.warning, 0.12),
                            borderColor: tint(p.warning, 0.5),
                            child: Text(
                              'Passwords and keys cannot be saved here yet, because INTERNAL_API_KEY is not set in this service\'s .env file.',
                              style: TextStyle(color: p.textStrong, height: 1.4),
                            ),
                          ),
                        ),
                      if (data.pendingRestart.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Panel(
                            color: tint(p.warning, 0.12),
                            borderColor: tint(p.warning, 0.5),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(Icons.restart_alt, color: p.warning),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Restart ${_service.name} for these to apply: ${data.pendingRestart.join(', ')}.',
                                    style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700, height: 1.4),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (widget.serviceId == 'auth') const _MailCard(),
                      TextField(
                        controller: _search,
                        onChanged: (v) => setState(() => _q = v),
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search),
                          hintText: 'Find a setting by name, group or .env variable',
                        ),
                      ),
                      if (shown.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(32),
                          child: Center(child: Text('No setting matches "${_q.trim()}".', style: TextStyle(color: p.textMuted))),
                        ),
                      for (final g in groups) ...[
                        const SizedBox(height: 18),
                        SectionLabel(g),
                        const SizedBox(height: 6),
                        Panel(
                          padding: EdgeInsets.zero,
                          child: Column(
                            children: [
                              for (final entry in shown.where((x) => x.group == g).toList().asMap().entries) ...[
                                if (entry.key > 0) Divider(height: 1, color: p.outline),
                                _SettingTile(
                                  setting: entry.value,
                                  busy: _busy.contains(entry.value.key),
                                  onToggle: (on) => _toggle(entry.value, on),
                                  onEdit: () => _edit(entry.value),
                                  onReset: () => _reset(entry.value),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(GarbigoPalette p, ServiceSettings? data) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: Icon(Icons.arrow_back, color: p.textStrong),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_service.name, style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontSize: 22, fontWeight: FontWeight.w800)),
                if (data != null)
                  Text(
                    'Online, up ${_uptime(data.uptimeSeconds)}  ·  ${_plural(data.settings.length, 'setting')}  ·  '
                    '${data.changedHere == 0 ? 'nothing changed here' : '${data.changedHere} changed here'}',
                    style: TextStyle(color: p.textMuted, fontSize: 12.5),
                  ),
              ],
            ),
          ),
          IconButton(tooltip: 'Reload', onPressed: _reload, icon: Icon(Icons.refresh, color: p.textStrong)),
        ],
      ),
    );
  }
}

class _SettingTile extends StatelessWidget {
  const _SettingTile({required this.setting, required this.busy, required this.onToggle, required this.onEdit, required this.onReset});

  final SettingItem setting;
  final bool busy;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEdit;
  final VoidCallback onReset;

  String _shown() {
    final s = setting;
    if (s.secret) return s.isSet ? 'Saved, hidden' : 'Not set';
    final v = s.value;
    if (v == null || v.isEmpty) return 'Not set';
    return v;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = setting;
    final tags = <Widget>[
      if (s.locked) _Tag('.env only', p.textMuted),
      if (s.overridden) _Tag('Changed here', p.primary),
      if (s.restart && !s.locked) _Tag('Needs a restart', p.warning),
      if (s.pendingRestart) _Tag('Waiting for restart', p.warning),
    ];
    final Widget control;
    if (busy) {
      control = const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2));
    } else if (s.isSwitch) {
      control = Switch(value: s.on, onChanged: s.locked ? null : onToggle);
    } else if (s.locked) {
      control = Icon(Icons.lock_outline, color: p.textMuted, size: 20);
    } else {
      control = IconButton(tooltip: 'Change', onPressed: onEdit, icon: Icon(Icons.edit_outlined, color: p.textStrong));
    }
    return InkWell(
      onTap: s.isSwitch || s.locked || busy ? null : onEdit,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.label, style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700, fontSize: 14.5)),
                  if (s.description.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(s.description, style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.35)),
                  ],
                  if (!s.isSwitch) ...[
                    const SizedBox(height: 4),
                    Text(
                      _shown(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: s.secret ? p.textMuted : p.textStrong, fontSize: 13, fontFamily: 'monospace'),
                    ),
                  ],
                  if (s.envName != null || tags.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (s.envName != null) Text(s.envName!, style: TextStyle(color: p.textMuted, fontSize: 11.5, fontFamily: 'monospace')),
                        ...tags,
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (s.overridden && !s.locked && !busy)
                  IconButton(tooltip: 'Use the .env value', onPressed: onReset, icon: Icon(Icons.undo, color: p.textMuted, size: 20)),
                control,
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------- edit dialog

class _EditDialog extends StatefulWidget {
  const _EditDialog({required this.setting, required this.serviceName});

  final SettingItem setting;
  final String serviceName;

  @override
  State<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends State<_EditDialog> {
  late final TextEditingController _controller;
  String? _choice;
  bool _show = false;
  String? _error;

  SettingItem get s => widget.setting;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: s.secret ? '' : (s.value ?? ''));
    _choice = s.choices.contains(s.value) ? s.value : null;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final raw = s.kind == 'choice' ? (_choice ?? '') : _controller.text;
    final value = s.secret ? raw.replaceAll('\n', '').trim() : raw.trim();
    if (value.isEmpty) {
      setState(() => _error = 'Enter a value.');
      return;
    }
    if (s.kind == 'number' && double.tryParse(value) == null) {
      setState(() => _error = 'Enter a number.');
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final help = <String>[
      if (s.description.isNotEmpty) s.description,
      if (s.envName != null) 'Normally set by ${s.envName} in .env.',
      if (s.restart) 'This one applies after ${widget.serviceName} restarts.' else 'It applies straight away.',
      if (s.secret) 'It is encrypted when saved and is not shown again.',
    ].join(' ');
    return AlertDialog(
      title: Text(s.label),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(help, style: TextStyle(color: p.textMuted, fontSize: 13, height: 1.4)),
            const SizedBox(height: 14),
            if (s.kind == 'choice')
              DropdownButtonFormField<String>(
                initialValue: _choice,
                items: [for (final c in s.choices) DropdownMenuItem(value: c, child: Text(c))],
                onChanged: (v) => setState(() => _choice = v),
                decoration: InputDecoration(labelText: s.label, errorText: _error),
              )
            else
              TextField(
                controller: _controller,
                autofocus: true,
                obscureText: s.secret && !_show,
                keyboardType: s.kind == 'number' ? const TextInputType.numberWithOptions(decimal: true, signed: true) : TextInputType.text,
                inputFormatters: s.kind == 'number' ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-]'))] : null,
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: s.secret ? 'New value' : s.label,
                  errorText: _error,
                  suffixIcon: s.secret
                      ? IconButton(
                          tooltip: _show ? 'Hide' : 'Show what I type',
                          onPressed: () => setState(() => _show = !_show),
                          icon: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                        )
                      : null,
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        ElevatedButton(onPressed: _submit, child: const Text('Save')),
      ],
    );
  }
}

Future<bool> _confirm(BuildContext context, {required String title, required String message, required String confirm}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
        ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(confirm)),
      ],
    ),
  );
  return ok == true;
}

// -------------------------------------------------------------------------------------------------------- mail card

/// Whether email is set up, and a button that signs in to the mail server and sends a test message.
class _MailCard extends ConsumerStatefulWidget {
  const _MailCard();

  @override
  ConsumerState<_MailCard> createState() => _MailCardState();
}

class _MailCardState extends ConsumerState<_MailCard> {
  final TextEditingController _to = TextEditingController();
  bool _testing = false;
  bool? _ok;
  String? _result;

  @override
  void initState() {
    super.initState();
    _to.text = ref.read(userProvider).user?.email ?? '';
  }

  @override
  void dispose() {
    _to.dispose();
    super.dispose();
  }

  Future<void> _test() async {
    setState(() {
      _testing = true;
      _ok = null;
      _result = null;
    });
    try {
      final r = await ref.read(rootDioProvider).post(
        '/admin/mail/test',
        data: {'to': _to.text.trim()},
        options: Options(receiveTimeout: const Duration(seconds: 40), sendTimeout: const Duration(seconds: 40)),
      );
      final body = r.data is Map ? r.data as Map : const {};
      if (!mounted) return;
      setState(() {
        _ok = body['success'] == true;
        _result = (body['message'] ?? '').toString();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _ok = false;
        _result = describeServiceError(e);
      });
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final status = ref.watch(mailStatusProvider);
    final headline = status.maybeWhen(
      data: (m) => m.configured
          ? 'Sending as ${m.username} through ${m.host}. The password has ${m.passwordLength} characters${m.gmail && m.passwordLength != 16 ? ', and a Gmail App Password has 16' : ''}.'
          : 'No mail account is set up yet.',
      orElse: () => 'Checking the mail account.',
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.mark_email_read_outlined, color: p.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('Email', style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontWeight: FontWeight.w800, fontSize: 17)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(headline, style: TextStyle(color: p.textStrong, height: 1.4)),
            const SizedBox(height: 4),
            Text(
              'Change the address and password in the Email group below. They work on the next email, with no restart. '
              'For Gmail use an App Password (16 letters from myaccount.google.com/apppasswords), not the normal password.',
              style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.4),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _to,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Send a test email to', isDense: true),
                  ),
                ),
                const SizedBox(width: 10),
                ElevatedButton.icon(
                  onPressed: _testing ? null : _test,
                  icon: _testing
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.send_outlined, size: 18),
                  label: Text(_testing ? 'Testing' : 'Test'),
                ),
              ],
            ),
            if (_result != null) ...[
              const SizedBox(height: 12),
              Panel(
                color: tint(_ok == true ? p.success : p.danger, 0.1),
                borderColor: tint(_ok == true ? p.success : p.danger, 0.5),
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(_ok == true ? Icons.check_circle_outline : Icons.error_outline, color: _ok == true ? p.success : p.danger, size: 20),
                    const SizedBox(width: 10),
                    Expanded(child: SelectableText(_result!, style: TextStyle(color: p.textStrong, height: 1.4))),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
