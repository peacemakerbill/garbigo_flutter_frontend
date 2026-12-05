import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/ui/toaster.dart';
import 'package:garbigo_frontend/core/widgets/panel.dart';
import 'package:garbigo_frontend/features/admin/call_server.dart';
import 'package:garbigo_frontend/features/admin/folder_picker.dart';
import 'package:garbigo_frontend/features/admin/messenger_storage.dart';
import 'package:garbigo_frontend/features/admin/services_page.dart';
import 'package:garbigo_frontend/features/calls/call_providers.dart';
import 'package:garbigo_frontend/features/calls/call_repository.dart';
import 'package:garbigo_frontend/features/workspace/widgets/shell_navigation.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';
import 'package:material_ui/material_ui.dart';

String _size(int? mb) {
  if (mb == null) return '';
  if (mb >= 1024 * 1024) return '${(mb / (1024 * 1024)).toStringAsFixed(1)} TB';
  if (mb >= 1024) return '${(mb / 1024).toStringAsFixed(1)} GB';
  return '$mb MB';
}

Future<bool> _ask(BuildContext context, {required String title, required String message, required String confirm}) async {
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

/// Opens the Messenger settings inside the dashboard, so the menus stay where they are, or as a page of its own when there
/// is no dashboard around.
void openMessengerAdmin(BuildContext context) {
  final stack = ShellNavigator.state;
  final route = MaterialPageRoute<void>(builder: (_) => const MessengerAdminPage());
  if (stack != null) {
    stack.push(route);
  } else {
    Navigator.of(context).push(route);
  }
}

/// Administrators: everything about Messenger in one place. The switches for what people can do, call recording, and
/// where files and videos are kept. A change applies straight away, with no restart.
class MessengerAdminPage extends ConsumerStatefulWidget {
  const MessengerAdminPage({super.key});

  @override
  ConsumerState<MessengerAdminPage> createState() => _MessengerAdminPageState();
}

class _MessengerAdminPageState extends ConsumerState<MessengerAdminPage> {
  final Set<String> _busy = {};

  void _reload() {
    ref.invalidate(serviceSettingsProvider('messenger'));
    ref.invalidate(callSettingsProvider);
    ref.invalidate(storageSettingsProvider);
    ref.invalidate(callServerProvider);
  }

  Future<void> _toggleFeature(SettingItem s, bool on) async {
    if (_busy.contains(s.key)) return;
    if (!on) {
      final ok = await _ask(
        context,
        title: 'Turn off ${s.label}?',
        message: 'People who try it are told it is unavailable. Nothing already saved is lost, and you can turn it back on at any time.',
        confirm: 'Turn off',
      );
      if (!ok || !mounted) return;
    }
    setState(() => _busy.add(s.key));
    try {
      await ref.read(rootDioProvider).put('/admin/services/messenger/settings/${Uri.encodeComponent(s.key)}', data: {'value': on ? 'true' : 'false'});
      ref.invalidate(serviceSettingsProvider('messenger'));
      Toaster.success(on ? '${s.label} is on.' : '${s.label} is off.');
    } catch (e) {
      Toaster.error(describeServiceError(e));
    } finally {
      if (mounted) setState(() => _busy.remove(s.key));
    }
  }

  Future<void> _toggleRecording(bool on) async {
    if (_busy.contains('recording')) return;
    if (!on) {
      final ok = await _ask(
        context,
        title: 'Turn off call recording?',
        message: 'Recording disappears for everyone straight away. Any recording running now is stopped and saved. '
            'Videos already saved are kept, and you can turn recording back on at any time.',
        confirm: 'Turn off',
      );
      if (!ok || !mounted) return;
    }
    setState(() => _busy.add('recording'));
    try {
      await ref.read(callRepositoryProvider).setRecordingEnabled(on);
      ref.invalidate(callSettingsProvider);
      Toaster.success(on ? 'Call recording is on.' : 'Call recording is off.');
    } catch (e) {
      Toaster.error(describeServiceError(e));
    } finally {
      if (mounted) setState(() => _busy.remove('recording'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final features = ref.watch(serviceSettingsProvider('messenger'));
    final calls = ref.watch(callSettingsProvider);
    final storage = ref.watch(storageSettingsProvider);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: RefreshIndicator(
              color: p.primary,
              onRefresh: () async {
                _reload();
                await ref.read(storageSettingsProvider.future).catchError((_) => const StorageSettings());
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                children: [
                  Row(
                    children: [
                      IconButton(tooltip: 'Back', onPressed: () => Navigator.of(context).maybePop(), icon: Icon(Icons.arrow_back, color: p.textStrong)),
                      Expanded(
                        child: Text(
                          'Messenger settings',
                          style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontSize: 22, fontWeight: FontWeight.w800),
                        ),
                      ),
                      IconButton(tooltip: 'Reload', onPressed: _reload, icon: Icon(Icons.refresh, color: p.textStrong)),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                    child: Text(
                      'What people can do in Messenger, call recording, and where files and videos are kept. A change applies straight away, with no restart.',
                      style: TextStyle(color: p.textMuted, height: 1.4),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const SectionLabel('What people can do'),
                  const SizedBox(height: 6),
                  Panel(
                    padding: EdgeInsets.zero,
                    child: features.when(
                      skipLoadingOnReload: true,
                      loading: () => const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
                      error: (e, _) => _Failed(message: describeServiceError(e), onRetry: _reload),
                      data: (data) {
                        final switches = data.settings.where((s) => s.isFeature && s.isSwitch).toList();
                        if (switches.isEmpty) {
                          return Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text('Messenger lists no switches yet.', style: TextStyle(color: p.textMuted)),
                          );
                        }
                        return Column(
                          children: [
                            for (final entry in switches.asMap().entries) ...[
                              if (entry.key > 0) Divider(height: 1, color: p.outline),
                              _SwitchRow(
                                title: entry.value.label,
                                subtitle: entry.value.description,
                                value: entry.value.on,
                                busy: _busy.contains(entry.value.key),
                                locked: entry.value.locked,
                                onChanged: (on) => _toggleFeature(entry.value, on),
                              ),
                            ],
                          ],
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 18),
                  const SectionLabel('Call server'),
                  const SizedBox(height: 6),
                  const _CallServerCard(),
                  const SizedBox(height: 18),
                  const SectionLabel('Call recording'),
                  const SizedBox(height: 6),
                  Panel(
                    padding: EdgeInsets.zero,
                    child: calls.when(
                      skipLoadingOnReload: true,
                      loading: () => const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
                      error: (e, _) => _Failed(message: describeServiceError(e), onRetry: _reload),
                      data: (c) => Column(
                        children: [
                          _SwitchRow(
                            title: 'Allow call recording',
                            subtitle: c.recordingEnabled
                                ? 'Hosts and co-hosts can record. Everyone in the call is told.'
                                : 'Off. Nobody sees recording controls, and videos already saved stay where they are.',
                            value: c.recordingEnabled,
                            busy: _busy.contains('recording'),
                            locked: !c.canManage,
                            onChanged: _toggleRecording,
                          ),
                          if (c.recordingEnabled && !c.storageReady)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                              child: Text(c.storageProblem ?? 'Recording storage is not ready.', style: TextStyle(color: p.danger, fontSize: 13, height: 1.4)),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  storage.when(
                    skipLoadingOnReload: true,
                    loading: () => const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
                    error: (e, _) => Panel(child: _Failed(message: describeServiceError(e), onRetry: _reload)),
                    data: (s) => KeyedSubtree(
                      key: ValueKey(s.fingerprint),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _RecordingsCard(settings: s),
                          const SizedBox(height: 18),
                          const SectionLabel('Files and pictures'),
                          const SizedBox(height: 6),
                          _AttachmentsCard(settings: s),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ServiceSettingsPage(serviceId: 'messenger'))),
                      icon: const Icon(Icons.tune_outlined),
                      label: const Text('All Messenger settings'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Failed extends StatelessWidget {
  const _Failed({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message, style: TextStyle(color: p.danger, height: 1.4)),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.busy,
    required this.locked,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final bool busy;
  final bool locked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w800, fontSize: 14.5)),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(subtitle, style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.35)),
                ],
                if (locked) ...[
                  const SizedBox(height: 4),
                  Text('Set in .env only', style: TextStyle(color: p.textMuted, fontSize: 11.5, fontWeight: FontWeight.w700)),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (busy)
            const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
          else
            Switch(value: value, onChanged: locked ? null : onChanged),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------------------------------------- shared bits

class _Outcome {
  const _Outcome(this.ok, this.text);

  final bool ok;
  final String text;
}

class _OutcomeLine extends StatelessWidget {
  const _OutcomeLine(this.outcome);

  final _Outcome outcome;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = outcome.ok ? p.success : p.danger;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tint(color, 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: tint(color, 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(outcome.ok ? Icons.check_circle_outline : Icons.error_outline, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(outcome.text, style: TextStyle(color: p.textStrong, height: 1.4, fontSize: 13))),
        ],
      ),
    );
  }
}

class _Where extends StatelessWidget {
  const _Where({required this.location, required this.freeMb, required this.ready, required this.problem, required this.fromDashboard});

  final String location;
  final int? freeMb;
  final bool ready;
  final String? problem;
  final bool fromDashboard;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tone = ready ? p.success : p.danger;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _Pill(ready ? 'Ready' : 'Not ready', tone),
            _Pill(fromDashboard ? 'Set here' : 'From .env', fromDashboard ? p.primary : p.textMuted),
            if (freeMb != null) _Pill('${_size(freeMb)} free', p.textMuted),
          ],
        ),
        if (location.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('Saved in', style: TextStyle(color: p.textMuted, fontSize: 12)),
          SelectableText(location, style: TextStyle(color: p.textStrong, fontSize: 13, fontFamily: 'monospace')),
        ],
        if (!ready) ...[
          const SizedBox(height: 8),
          Text(problem ?? 'This storage cannot be used right now.', style: TextStyle(color: p.danger, fontSize: 13, height: 1.4)),
        ],
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.label, this.color);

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

class _Buttons extends StatelessWidget {
  const _Buttons({required this.busy, required this.canReset, required this.onTry, required this.onSave, required this.onReset});

  final bool busy;
  final bool canReset;
  final VoidCallback onTry;
  final VoidCallback onSave;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Wrap(
        spacing: 10,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          OutlinedButton(onPressed: busy ? null : onTry, child: const Text('Try it')),
          ElevatedButton(
            onPressed: busy ? null : onSave,
            child: busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Save'),
          ),
          if (canReset) TextButton(onPressed: busy ? null : onReset, child: const Text('Use .env')),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------- attachments

class _AttachmentsCard extends ConsumerStatefulWidget {
  const _AttachmentsCard({required this.settings});

  final StorageSettings settings;

  @override
  ConsumerState<_AttachmentsCard> createState() => _AttachmentsCardState();
}

class _AttachmentsCardState extends ConsumerState<_AttachmentsCard> {
  late String _mode;
  late final TextEditingController _root;
  late final TextEditingController _mount;
  late final TextEditingController _directory;
  late bool _requireMount;
  bool _busy = false;
  _Outcome? _outcome;

  AttachmentsStorage get _a => widget.settings.attachments;
  StorageRepository get _repo => ref.read(storageRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _mode = _a.mode == 'NETWORK' ? 'NETWORK' : 'LOCAL';
    _root = TextEditingController(text: _a.root);
    _mount = TextEditingController(text: _a.networkMountPath);
    _directory = TextEditingController(text: _a.networkDirectory);
    _requireMount = _a.networkRequireMount;
  }

  @override
  void dispose() {
    _root.dispose();
    _mount.dispose();
    _directory.dispose();
    super.dispose();
  }

  bool get _network => _mode == 'NETWORK';

  String? _missing() {
    if (!_network && _root.text.trim().isEmpty) return 'Choose the folder first.';
    if (_network && _mount.text.trim().isEmpty) return 'Choose where the share is mounted first.';
    return null;
  }

  Future<void> _check() async {
    final missing = _missing();
    if (missing != null) {
      setState(() => _outcome = _Outcome(false, missing));
      return;
    }
    setState(() {
      _busy = true;
      _outcome = null;
    });
    try {
      final r = await _repo.checkAttachments(_mode, _root.text.trim(), _mount.text.trim(), _directory.text.trim(), _requireMount);
      if (!mounted) return;
      setState(() => _outcome = r.ok
          ? _Outcome(true, 'This works. Files would be saved in ${r.location ?? 'that folder'}${r.freeMb == null ? '' : ', with ${_size(r.freeMb)} free'}.')
          : _Outcome(false, r.problem ?? 'This folder cannot be used.'));
    } catch (e) {
      if (mounted) setState(() => _outcome = _Outcome(false, describeServiceError(e)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    final missing = _missing();
    if (missing != null) {
      setState(() => _outcome = _Outcome(false, missing));
      return;
    }
    setState(() {
      _busy = true;
      _outcome = null;
    });
    try {
      await _repo.saveAttachments(_mode, _root.text.trim(), _mount.text.trim(), _directory.text.trim(), _requireMount);
      ref.invalidate(storageSettingsProvider);
      Toaster.success('Saved. New files go there from now on.');
    } catch (e) {
      if (mounted) setState(() => _outcome = _Outcome(false, describeServiceError(e)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    final ok = await _ask(
      context,
      title: 'Go back to the .env values?',
      message: 'New chat files are saved where the server\'s .env file says. Files already saved are kept and still open.',
      confirm: 'Use .env',
    );
    if (!ok || !mounted) return;
    setState(() {
      _busy = true;
      _outcome = null;
    });
    try {
      await _repo.resetAttachments();
      ref.invalidate(storageSettingsProvider);
      Toaster.success('Using the .env values again.');
    } catch (e) {
      if (mounted) setState(() => _outcome = _Outcome(false, describeServiceError(e)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final a = _a;
    final repo = _repo;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Where chat files, group pictures and statuses are saved', style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w800, height: 1.35)),
          const SizedBox(height: 4),
          Text(
            'Files saved before a change stay where they are and keep opening. Only new files go to the new folder.',
            style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.4),
          ),
          const SizedBox(height: 12),
          _Where(location: a.location, freeMb: a.freeMb, ready: a.ready, problem: a.problem, fromDashboard: a.fromDashboard),
          const SizedBox(height: 16),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'LOCAL', label: Text('This server'), icon: Icon(Icons.dns_outlined)),
              ButtonSegment(value: 'NETWORK', label: Text('A network share'), icon: Icon(Icons.lan_outlined)),
            ],
            selected: {_mode},
            onSelectionChanged: _busy ? null : (set) => setState(() => _mode = set.first),
          ),
          const SizedBox(height: 14),
          if (!_network)
            FolderField(
              label: 'Folder',
              controller: _root,
              browse: repo.browse,
              create: repo.createFolder,
              enabled: !_busy,
              hint: '/srv/garbigo/files',
              helper: 'Type a full path inside one of the allowed folders, or press the folder button to browse. It is created if it does not exist.',
            )
          else ...[
            FolderField(
              label: 'Where the share is mounted',
              controller: _mount,
              browse: repo.browse,
              create: repo.createFolder,
              enabled: !_busy,
              hint: '/mnt/garbigo',
              helper: 'The server never mounts anything itself. Mount the share first, then pick or type where it is mounted.',
            ),
            const SizedBox(height: 14),
            FolderField(
              label: 'Folder inside the share',
              controller: _directory,
              browse: repo.browse,
              create: repo.createFolder,
              enabled: !_busy,
              hint: 'garbigo-messenger',
              helper: 'Pick or type a folder inside the share. Leave blank to use the share itself.',
              relativeTo: () => _mount.text,
            ),
            const SizedBox(height: 6),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _requireMount,
              onChanged: _busy ? null : (v) => setState(() => _requireMount = v),
              title: Text('Refuse if it is not a real network share', style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700)),
              subtitle: Text(
                'Stops files filling this server\'s own disk when the share is not mounted.',
                style: TextStyle(color: p.textMuted, fontSize: 12.5),
              ),
            ),
          ],
          if (widget.settings.allowedRoots.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Allowed folders: ${widget.settings.allowedRoots.join(', ')}', style: TextStyle(color: p.textMuted, fontSize: 12)),
          ],
          if (_outcome != null) _OutcomeLine(_outcome!),
          _Buttons(busy: _busy, canReset: a.fromDashboard, onTry: _check, onSave: _save, onReset: _reset),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------------------------------------- recordings

class _RecordingsCard extends ConsumerStatefulWidget {
  const _RecordingsCard({required this.settings});

  final StorageSettings settings;

  @override
  ConsumerState<_RecordingsCard> createState() => _RecordingsCardState();
}

class _RecordingsCardState extends ConsumerState<_RecordingsCard> {
  late final TextEditingController _subfolder;
  late final TextEditingController _minFree;
  bool _busy = false;
  String? _minFreeError;
  _Outcome? _outcome;

  RecordingsStorage get _r => widget.settings.recordings;
  StorageRepository get _repo => ref.read(storageRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _subfolder = TextEditingController(text: _r.subfolder);
    _minFree = TextEditingController(text: _r.minFreeMb.toString());
  }

  @override
  void dispose() {
    _subfolder.dispose();
    _minFree.dispose();
    super.dispose();
  }

  int? _minFreeValue() {
    final v = int.tryParse(_minFree.text.trim());
    final bad = v == null || v < 0;
    setState(() => _minFreeError = bad ? 'Enter a whole number, 0 or more.' : null);
    return bad ? null : v;
  }

  Future<void> _check() async {
    final min = _minFreeValue();
    if (min == null) return;
    setState(() {
      _busy = true;
      _outcome = null;
    });
    try {
      final r = await _repo.checkRecordings(_subfolder.text.trim(), min);
      if (!mounted) return;
      setState(() => _outcome = r.ok
          ? _Outcome(true, 'This works. Recordings would be saved in ${r.location ?? 'that folder'}${r.freeMb == null ? '' : ', with ${_size(r.freeMb)} free'}.')
          : _Outcome(false, r.problem ?? 'This folder cannot be used.'));
    } catch (e) {
      if (mounted) setState(() => _outcome = _Outcome(false, describeServiceError(e)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    final min = _minFreeValue();
    if (min == null) return;
    setState(() {
      _busy = true;
      _outcome = null;
    });
    try {
      await _repo.saveRecordings(_subfolder.text.trim(), min);
      ref.invalidate(storageSettingsProvider);
      ref.invalidate(callSettingsProvider);
      Toaster.success('Saved. New recordings go there from now on.');
    } catch (e) {
      if (mounted) setState(() => _outcome = _Outcome(false, describeServiceError(e)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    final ok = await _ask(
      context,
      title: 'Go back to the .env values?',
      message: 'New recordings use the .env folder and free space limit. Recordings already saved are kept and still play.',
      confirm: 'Use .env',
    );
    if (!ok || !mounted) return;
    setState(() {
      _busy = true;
      _outcome = null;
    });
    try {
      await _repo.resetRecordings();
      ref.invalidate(storageSettingsProvider);
      ref.invalidate(callSettingsProvider);
      Toaster.success('Using the .env values again.');
    } catch (e) {
      if (mounted) setState(() => _outcome = _Outcome(false, describeServiceError(e)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = _r;
    final repo = _repo;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Where call videos are saved', style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w800, height: 1.35)),
          const SizedBox(height: 4),
          Text(
            'Videos saved before a change stay where they are and keep playing. Only new recordings go to the new folder.',
            style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.4),
          ),
          const SizedBox(height: 12),
          _Where(location: r.location, freeMb: r.freeMb, ready: r.ready, problem: r.problem, fromDashboard: r.fromDashboard),
          const SizedBox(height: 16),
          FolderField(
            label: 'Folder for new recordings',
            controller: _subfolder,
            browse: repo.browse,
            create: repo.createFolder,
            enabled: !_busy && r.sharedFolder.isNotEmpty,
            hint: 'team-calls',
            helper: 'Pick or type a folder inside the recorder folder${r.sharedFolder.isEmpty ? '' : ' (${r.sharedFolder})'}, and add new ones from the picker. '
                'The recorder folder itself is set in .env, because the recorder runs in Docker and can only write to the folder mounted into it. '
                'To use another disk or share, point that setting at it and restart the recorder.',
            relativeTo: () => r.sharedFolder,
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _minFree,
            enabled: !_busy,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (_) => setState(() => _minFreeError = null),
            decoration: InputDecoration(
              labelText: 'Stop recording when free space is below (MB)',
              helperText: '0 turns the check off. The .env value is ${r.envMinFreeMb}.',
              errorText: _minFreeError,
            ),
          ),
          if (_outcome != null) _OutcomeLine(_outcome!),
          _Buttons(busy: _busy, canReset: r.fromDashboard, onTry: _check, onSave: _save, onReset: _reset),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------- call server

class _CallServerCard extends ConsumerStatefulWidget {
  const _CallServerCard();

  @override
  ConsumerState<_CallServerCard> createState() => _CallServerCardState();
}

class _CallServerCardState extends ConsumerState<_CallServerCard> {
  bool _busy = false;
  _Outcome? _outcome;

  Future<void> _run(Future<CallServerStatus> Function(CallServerRepository repo) action) async {
    setState(() {
      _busy = true;
      _outcome = null;
    });
    try {
      final status = await action(ref.read(callServerRepositoryProvider));
      ref.invalidate(callServerProvider);
      if (!mounted) return;
      setState(() => _outcome = _Outcome(status.ok, status.message.isEmpty ? status.state : status.message));
    } catch (e) {
      if (mounted) setState(() => _outcome = _Outcome(false, describeServiceError(e)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _label(String state) {
    switch (state) {
      case 'HEALTHY':
        return 'Running';
      case 'STARTING':
        return 'Starting';
      case 'KEY_MISMATCH':
        return 'Wrong key';
      case 'DOCKER_UNAVAILABLE':
        return 'Docker problem';
      case 'NOT_CONFIGURED':
        return 'Not set up';
      case 'UNMANAGED':
        return 'Not managed';
      default:
        return 'Not running';
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final server = ref.watch(callServerProvider);
    return Panel(
      child: server.when(
        skipLoadingOnReload: true,
        loading: () => const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
        error: (e, _) => _Failed(message: describeServiceError(e), onRetry: () => ref.invalidate(callServerProvider)),
        data: (s) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _Pill(_label(s.state), s.ok ? p.success : p.danger),
                _Pill(s.managed ? 'Started by Messenger' : 'You run it', s.managed ? p.primary : p.textMuted),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              s.ok
                  ? 'The media server for calls is up. If it ever stops, Messenger starts it again by itself.'
                  : s.message,
              style: TextStyle(color: s.ok ? p.textStrong : p.danger, height: 1.4, fontSize: 13),
            ),
            if (s.url.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Apps connect to', style: TextStyle(color: p.textMuted, fontSize: 12)),
              SelectableText(s.url, style: TextStyle(color: p.textStrong, fontSize: 13, fontFamily: 'monospace')),
            ],
            if (s.lastAction.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Last action: ${s.lastAction}', style: TextStyle(color: p.textMuted, fontSize: 12)),
            ],
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton(
                    onPressed: _busy ? null : () => ref.invalidate(callServerProvider),
                    child: const Text('Check now'),
                  ),
                  if (s.managed && !s.ok)
                    ElevatedButton(
                      onPressed: _busy ? null : () => _run((repo) => repo.start()),
                      child: _busy
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Text('Start'),
                    ),
                  if (s.managed)
                    TextButton(
                      onPressed: _busy ? null : () => _run((repo) => repo.repair()),
                      child: const Text('Repair'),
                    ),
                ],
              ),
            ),
            if (_outcome != null) _OutcomeLine(_outcome!),
          ],
        ),
      ),
    );
  }
}
