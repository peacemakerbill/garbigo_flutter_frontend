import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/widgets/panel.dart';
import 'package:garbigo_frontend/features/admin/admin_charts.dart';
import 'package:garbigo_frontend/features/admin/admin_data.dart';
import 'package:garbigo_frontend/features/admin/admin_widgets.dart';
import 'package:garbigo_frontend/features/admin/command_centre_page.dart' show healthColor;
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';

/// Is everything running, how big is the data, and who changed what. The checks run on the server and repeat every
/// 30 seconds while the page is open.
class SystemPage extends ConsumerStatefulWidget {
  const SystemPage({super.key});

  @override
  ConsumerState<SystemPage> createState() => _SystemPageState();
}

class _SystemPageState extends ConsumerState<SystemPage> {
  static const int _pageSize = 25;

  Timer? _timer;
  Json? _health;
  String? _error;
  bool _loading = true;
  bool _healthFailed = false;
  DateTime? _checked;

  final List<Json> _audit = [];
  int _auditPage = 0;
  bool _auditMore = false;
  bool _auditLoading = false;
  bool _auditFailed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadHealth();
      _loadAudit(reset: true);
    });
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _loadHealth(silent: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadHealth({bool silent = false}) async {
    if (!mounted) return;
    if (!silent) setState(() => _loading = true);
    try {
      final body = await getRaw(ref, collectionDioProvider, '/admin/system/health');
      if (!mounted) return;
      setState(() {
        _health = asJson(body);
        _healthFailed = false;
        _checked = DateTime.now();
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _healthFailed = true;
        _error = failureMessage(e);
        _loading = false;
      });
    }
  }

  Future<void> _loadAudit({bool reset = false}) async {
    if (!mounted || _auditLoading) return;
    setState(() {
      _auditLoading = true;
      _auditFailed = false;
      if (reset) {
        _audit.clear();
        _auditPage = 0;
      }
    });
    try {
      final body = await getRaw(ref, collectionDioProvider, '/admin/audit', query: {'page': _auditPage, 'size': _pageSize});
      if (!mounted) return;
      final rows = extractItems(body);
      setState(() {
        _audit.addAll(rows);
        _auditMore = hasMorePages(body, _auditPage, _pageSize, rows.length);
        _auditPage += 1;
        _auditLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _auditLoading = false;
        _auditFailed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return RefreshIndicator(
      color: p.primary,
      onRefresh: () async {
        await _loadHealth();
        await _loadAudit(reset: true);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
        children: [
          Row(
            children: [
              Expanded(
                child: PanelTitle(
                  title: 'System health',
                  subtitle: _checked == null ? 'Checking the platform.' : 'Checked ${ago(_checked)}. Repeats every 30 seconds.',
                ),
              ),
              IconButton(
                tooltip: 'Check again',
                onPressed: _loading ? null : () => _loadHealth(),
                icon: Icon(Icons.refresh, color: p.textStrong),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_loading && _health == null)
            const LoadingPane()
          else if (_healthFailed && _health == null)
            ErrorPane(message: _error ?? 'The collection service did not answer.', onRetry: _loadHealth)
          else if (_health != null) ..._healthBody(context, _health!),
          const SizedBox(height: 18),
          _auditSection(context),
        ],
      ),
    );
  }

  List<Widget> _healthBody(BuildContext context, Json h) {
    final p = context.palette;
    final checks = objs(h['checks']);
    final data = obj(h['data']);
    final overall = text(h['overall']);
    final (headline, color, icon) = switch (overall) {
      'OK' => ('Everything is running', p.success, Icons.check_circle_outline),
      'OK_WITH_NOTES' => ('Running, with notes', p.warning, Icons.info_outline),
      _ => ('Something is down', p.danger, Icons.error_outline),
    };
    return [
      Panel(
        color: tint(color, p.isDark ? 0.12 : 0.07),
        borderColor: tint(color, 0.5),
        child: Row(
          children: [
            Icon(icon, color: color, size: 30),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(headline, style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontSize: 19, fontWeight: FontWeight.w700)),
                  Text(
                    '${checks.where((c) => text(c['status']) == 'UP').length} of ${checks.length} checks passed cleanly.',
                    style: TextStyle(color: p.textMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      AdaptiveGrid(
        minTileWidth: 280,
        children: [
          for (final c in checks) _checkCard(context, c),
        ],
      ),
      const SizedBox(height: 14),
      ChartPanel(
        title: 'Data held by the collection service',
        child: AdaptiveGrid(
          minTileWidth: 150,
          children: [
            _count(context, 'Pickups', asInt(data['collectionRequests'])),
            _count(context, 'Septic services', asInt(data['sewageRequests'])),
            _count(context, 'Complaints', asInt(data['complaints'])),
            _count(context, 'Ratings', asInt(data['ratings'])),
            _count(context, 'Cached users', asInt(data['cachedUsers'])),
            _count(context, 'Audit entries', asInt(data['auditEntries'])),
          ],
        ),
      ),
    ];
  }

  Widget _count(BuildContext context, String label, int value) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          compact(value),
          style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontSize: 24, fontWeight: FontWeight.w700),
        ),
        Text(label, style: TextStyle(color: p.textMuted, fontSize: 12.5)),
      ],
    );
  }

  Widget _checkCard(BuildContext context, Json c) {
    final p = context.palette;
    final status = text(c['status']);
    final color = healthColor(context, status);
    final label = switch (status) {
      'UP' => 'Running',
      'REACHABLE' => 'Answers',
      'DOWN' => 'Down',
      _ => 'Unknown',
    };
    return Panel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Dot(color: color, size: 12),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  text(c['label']),
                  style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              Pill(label, color: color),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            text(c['detail']),
            style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.35),
          ),
          const SizedBox(height: 8),
          Text(
            '${prettyEnum(text(c['kind']))}, ${asInt(c['latencyMs'])} ms',
            style: TextStyle(color: p.textMuted, fontSize: 11.5),
          ),
        ],
      ),
    );
  }

  // audit

  Widget _auditSection(BuildContext context) {
    final p = context.palette;
    return ChartPanel(
      title: 'Audit log',
      subtitle: 'Every change made through the admin routes, newest first. Reads are not recorded.',
      trailing: IconButton(
        tooltip: 'Reload',
        onPressed: _auditLoading ? null : () => _loadAudit(reset: true),
        icon: Icon(Icons.refresh, color: p.textStrong),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_audit.isEmpty && _auditLoading)
            const LoadingPane()
          else if (_audit.isEmpty && _auditFailed)
            Text('The audit log could not be read. Only administrators can open it.', style: TextStyle(color: p.danger))
          else if (_audit.isEmpty)
            const AllClear('No changes have been recorded yet.')
          else ...[
            for (final e in _audit) _auditRow(context, e),
            const SizedBox(height: 8),
            if (_auditMore)
              Center(
                child: OutlinedButton(
                  onPressed: _auditLoading ? null : () => _loadAudit(),
                  child: Text(_auditLoading ? 'Loading' : 'Show older'),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _auditRow(BuildContext context, Json e) {
    final p = context.palette;
    final status = asInt(e['status']);
    final ok = status >= 200 && status < 400;
    final who = text(e['actorName']).isEmpty ? text(e['actorId']) : text(e['actorName']);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Pill(text(e['method']), color: p.secondary),
              const SizedBox(width: 8),
              Pill('$status', color: ok ? p.success : p.danger),
              const Spacer(),
              Text(ago(e['at']), style: TextStyle(color: p.textMuted, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            text(e['path']),
            style: TextStyle(color: p.textStrong, fontSize: 13, fontWeight: FontWeight.w600),
          ),
          Text(
            '$who${text(e['roles']).isEmpty ? '' : ', ${text(e['roles'])}'}${text(e['ip']).isEmpty ? '' : ', ${text(e['ip'])}'}',
            style: TextStyle(color: p.textMuted, fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}
