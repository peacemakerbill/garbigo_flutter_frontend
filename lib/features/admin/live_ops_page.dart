import 'dart:async';
import 'dart:math' as math;
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/core/widgets/panel.dart';
import 'package:garbigo_frontend/features/admin/admin_charts.dart';
import 'package:garbigo_frontend/features/admin/admin_data.dart';
import 'package:garbigo_frontend/features/admin/admin_widgets.dart';
import 'package:garbigo_frontend/features/maps/garbigo_map.dart';
import 'package:garbigo_frontend/features/maps/geo_math.dart';
import 'package:garbigo_frontend/features/maps/map_models.dart';
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';

/// Every collector who is sharing a position and every open job, on one map that refreshes by itself. A job can be
/// handed to a collector from here.
class LiveOpsPage extends ConsumerStatefulWidget {
  const LiveOpsPage({super.key});

  @override
  ConsumerState<LiveOpsPage> createState() => _LiveOpsPageState();
}

class _LiveOpsPageState extends ConsumerState<LiveOpsPage> {
  static const Duration _every = Duration(seconds: 15);

  final GarbigoMapController _map = GarbigoMapController();
  Timer? _timer;
  Json? _data;
  String? _error;
  bool _loading = true;
  bool _fitted = false;
  bool _paused = false;
  bool _showCollectors = true;
  bool _showJobs = true;
  bool _onlyLate = false;
  String? _selected;
  DateTime? _updated;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    _timer = Timer.periodic(_every, (_) {
      if (!_paused) _load(silent: true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!mounted) return;
    if (!silent) setState(() => _loading = true);
    try {
      final body = await getRaw(ref, collectionDioProvider, '/admin/ops/live');
      if (!mounted) return;
      setState(() {
        _data = asJson(body);
        _updated = DateTime.now();
        _error = null;
        _loading = false;
      });
      if (!_fitted) {
        _fitted = true;
        Future<void>.delayed(const Duration(milliseconds: 700), () {
          if (mounted) _fit();
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = failureMessage(e);
        _loading = false;
      });
    }
  }

  // helpers

  LatLng? _pointOf(Json row) {
    final lat = row['latitude'];
    final lng = row['longitude'];
    if (lat is! num || lng is! num) return null;
    return LatLng(lat.toDouble(), lng.toDouble());
  }

  List<Json> get _jobs => objs(_data?['jobs']).where((j) => !_onlyLate || j['late'] == true).toList();
  List<Json> get _collectors => _onlyLate ? const <Json>[] : objs(_data?['collectors']);

  void _fit() {
    final points = <LatLng>[
      if (_showJobs)
        for (final j in _jobs)
          if (_pointOf(j) != null) _pointOf(j)!,
      if (_showCollectors)
        for (final c in _collectors)
          if (_pointOf(c) != null) _pointOf(c)!,
    ];
    if (points.isNotEmpty) _map.fit(points);
  }

  void _select(String key, LatLng? point) {
    setState(() => _selected = key);
    if (point != null) _map.moveTo(point, zoom: 15);
  }

  List<MapMarker> _markers() {
    final out = <MapMarker>[];
    if (_showJobs) {
      for (final j in _jobs) {
        final point = _pointOf(j);
        if (point == null) continue;
        final overdue = j['late'] == true;
        final waiting = text(j['status']) == 'PENDING';
        out.add(MapMarker(
          id: 'j-${j['id']}',
          point: point,
          label: '${_typeLabel(j)}, ${prettyEnum(text(j['status']))}, ${minutesText(asInt(j['waitingMinutes']))}',
          kind: overdue ? MarkerKind.jobLate : (waiting ? MarkerKind.place : MarkerKind.stop),
          onTap: () => _select('j:${j['id']}', null),
        ));
      }
    }
    if (_showCollectors) {
      for (final c in _collectors) {
        final point = _pointOf(c);
        if (point == null) continue;
        out.add(MapMarker(
          id: 'c-${c['id']}',
          point: point,
          label: '${text(c['name']).isEmpty ? 'Collector' : text(c['name'])}, ${c['busy'] == true ? 'busy' : 'free'}',
          kind: c['busy'] == true ? MarkerKind.collectorBusy : MarkerKind.collector,
          onTap: () => _select('c:${c['id']}', null),
        ));
      }
    }
    return out;
  }

  String _typeLabel(Json job) => text(job['type']) == 'SEPTIC' ? 'Septic service' : 'Pickup';

  Json? _selectedRow() {
    final key = _selected;
    if (key == null || _data == null) return null;
    final id = key.substring(2);
    final rows = key.startsWith('j:') ? objs(_data!['jobs']) : objs(_data!['collectors']);
    for (final row in rows) {
      if (text(row['id']) == id) return row;
    }
    return null;
  }

  // assign

  Future<void> _assign(Json job) async {
    final jobPoint = _pointOf(job);
    final options = objs(_data?['collectors']).toList();
    options.sort((a, b) {
      final busy = (a['busy'] == true ? 1 : 0) - (b['busy'] == true ? 1 : 0);
      if (busy != 0) return busy;
      final da = _distance(jobPoint, _pointOf(a));
      final db = _distance(jobPoint, _pointOf(b));
      return da.compareTo(db);
    });
    final chosen = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final p = ctx.palette;
        return AlertDialog(
          backgroundColor: p.surface,
          surfaceTintColor: Colors.transparent,
          title: const Text('Assign a collector'),
          content: SizedBox(
            width: 420,
            child: options.isEmpty
                ? const Text('No collector is sharing a position right now, so nobody can be offered this job from here.')
                : ListView(
                    shrinkWrap: true,
                    children: [
                      for (final c in options)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Dot(color: c['busy'] == true ? p.secondary : p.success),
                          title: Text(text(c['name']).isEmpty ? 'Collector' : text(c['name'])),
                          subtitle: Text(_collectorLine(c, jobPoint)),
                          onTap: () => Navigator.of(ctx).pop(text(c['id'])),
                        ),
                    ],
                  ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          ],
        );
      },
    );
    if (chosen == null || !mounted) return;
    final segment = text(job['type']) == 'SEPTIC' ? 'sewage-requests' : 'collections';
    try {
      await sendRequest(
        ref.read(collectionDioProvider),
        'PUT',
        '/admin/$segment/${job['id']}/assign',
        query: {'collectorId': chosen},
      );
      Helpers.showToast('Collector assigned.');
      await _load(silent: true);
    } catch (e) {
      Helpers.showToast(failureMessage(e), isError: true);
    }
  }

  double _distance(LatLng? a, LatLng? b) =>
      a == null || b == null ? double.infinity : haversineMeters(a, b);

  String _collectorLine(Json c, LatLng? jobPoint) {
    final parts = <String>[
      c['busy'] == true ? 'Busy with ${asInt(c['activeJobs'])}' : 'Free',
    ];
    final meters = _distance(jobPoint, _pointOf(c));
    if (meters.isFinite) {
      parts.add(meters < 1000 ? '${meters.round()} m away' : '${(meters / 1000).toStringAsFixed(1)} km away');
    }
    parts.add('seen ${agoSeconds(asInt(c['ageSeconds']))}');
    return parts.join(', ');
  }

  // build

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final wide = MediaQuery.of(context).size.width >= 980;
    final mapHeight = wide ? math.max(520.0, MediaQuery.of(context).size.height - 330) : 380.0;
    final data = _data;
    final summary = data == null ? null : obj(data['summary']);

    return RefreshIndicator(
      color: p.primary,
      onRefresh: () => _load(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
        children: [
          Row(
            children: [
              Expanded(
                child: PanelTitle(
                  title: 'Live operations',
                  subtitle: _updated == null
                      ? 'Collectors and open jobs, refreshed every ${_every.inSeconds} seconds.'
                      : 'Updated ${ago(_updated)}. Refreshes every ${_every.inSeconds} seconds${_paused ? ', paused' : ''}.',
                ),
              ),
              IconButton(
                tooltip: _paused ? 'Resume live updates' : 'Pause live updates',
                onPressed: () => setState(() => _paused = !_paused),
                icon: Icon(_paused ? Icons.play_arrow : Icons.pause, color: p.textStrong),
              ),
              IconButton(
                tooltip: 'Refresh now',
                onPressed: _loading ? null : () => _load(),
                icon: Icon(Icons.refresh, color: p.textStrong),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_error != null && data == null)
            ErrorPane(message: _error!, onRetry: _load)
          else if (_loading && data == null)
            const LoadingPane()
          else if (data != null) ...[
            if (summary != null) _summaryRow(context, summary),
            const SizedBox(height: 12),
            _filters(context),
            if (data['locationsAvailable'] == false)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: const InfoBanner(
                  message: 'Collector positions could not be read from the auth service, so only jobs are shown.',
                ),
              ),
            const SizedBox(height: 12),
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: SizedBox(height: mapHeight, child: _mapView(context))),
                  const SizedBox(width: 14),
                  SizedBox(width: 370, height: mapHeight, child: _side(context, scroll: true)),
                ],
              )
            else ...[
              SizedBox(height: mapHeight, child: _mapView(context)),
              const SizedBox(height: 14),
              _side(context, scroll: false),
            ],
          ],
        ],
      ),
    );
  }

  Widget _summaryRow(BuildContext context, Json s) {
    final p = context.palette;
    Widget chip(String label, int value, Color color) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(p.radius),
            border: Border.all(color: p.outline),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Dot(color: color),
              const SizedBox(width: 8),
              Text('$value', style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(width: 6),
              Text(label, style: TextStyle(color: p.textMuted, fontSize: 12.5)),
            ],
          ),
        );
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        chip('collectors online', asInt(s['collectorsOnline']), p.success),
        chip('busy', asInt(s['collectorsBusy']), p.secondary),
        chip('free', asInt(s['collectorsIdle']), p.primary),
        chip('waiting for a collector', asInt(s['jobsWaiting']), p.warning),
        chip('in progress', asInt(s['jobsActive']), p.tertiary),
        chip('running late', asInt(s['jobsLate']), p.danger),
      ],
    );
  }

  Widget _filters(BuildContext context) {
    final p = context.palette;
    FilterChip chip(String label, bool value, ValueChanged<bool> onChanged) => FilterChip(
          label: Text(label),
          selected: value,
          onSelected: onChanged,
          showCheckmark: false,
          selectedColor: p.primarySoft,
          backgroundColor: p.surface,
          side: BorderSide(color: value ? p.primary : p.outline),
          labelStyle: TextStyle(
            color: value ? p.primary : p.textMuted,
            fontWeight: value ? FontWeight.w700 : FontWeight.w500,
          ),
        );
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        chip('Collectors', _showCollectors, (v) => setState(() => _showCollectors = v)),
        chip('Jobs', _showJobs, (v) => setState(() => _showJobs = v)),
        chip('Late jobs only', _onlyLate, (v) => setState(() => _onlyLate = v)),
      ],
    );
  }

  Widget _mapView(BuildContext context) {
    final p = context.palette;
    final markers = _markers();
    return ClipRRect(
      borderRadius: BorderRadius.circular(p.radius),
      child: DecoratedBox(
        decoration: BoxDecoration(border: Border.all(color: p.outline)),
        child: Stack(
          children: [
            Positioned.fill(
              child: GarbigoMap(
                controller: _map,
                markers: markers,
                showMyLocation: false,
                zoom: 12,
              ),
            ),
            Positioned(
              top: 12,
              right: 12,
              child: MapFab(icon: Icons.center_focus_strong_outlined, tooltip: 'Show everything', onPressed: _fit),
            ),
            Positioned(left: 12, bottom: 24, child: _legend(context)),
            if (markers.isEmpty)
              Positioned.fill(
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(p.radius),
                      border: Border.all(color: p.outline),
                    ),
                    child: Text(
                      'No open jobs or collectors with a position right now.',
                      style: TextStyle(color: p.textStrong),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _legend(BuildContext context) {
    final p = context.palette;
    Widget item(Color color, String label) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Dot(color: color, size: 9),
              const SizedBox(width: 7),
              Text(label, style: TextStyle(color: p.textStrong, fontSize: 11.5)),
            ],
          ),
        );
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
      decoration: BoxDecoration(
        color: p.surface.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(p.radius),
        border: Border.all(color: p.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          item(p.primary, 'Free collector'),
          item(p.secondary, 'Busy collector'),
          item(p.tertiary, 'Waiting job'),
          item(p.warning, 'Job in progress'),
          item(p.danger, 'Late job'),
        ],
      ),
    );
  }

  // side panel

  Widget _side(BuildContext context, {required bool scroll}) {
    final p = context.palette;
    final selected = _selectedRow();
    final jobs = _jobs;
    final collectors = _collectors;
    final children = <Widget>[
      if (selected != null) ...[
        _detail(context, selected),
        const SizedBox(height: 14),
      ],
      _sectionHead(context, 'Jobs', jobs.length),
      if (jobs.isEmpty)
        const AllClear('No open jobs.')
      else
        for (final j in jobs.take(60)) _jobRow(context, j),
      const SizedBox(height: 14),
      _sectionHead(context, 'Collectors', collectors.length),
      if (collectors.isEmpty)
        Text(
          'Nobody is sharing a position. Collectors appear here while the app is open and sharing.',
          style: TextStyle(color: p.textMuted, fontSize: 12.5),
        )
      else
        for (final c in collectors.take(60)) _collectorRow(context, c),
    ];
    return Panel(
      padding: const EdgeInsets.all(14),
      child: scroll
          ? ListView(children: children)
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
    );
  }

  Widget _sectionHead(BuildContext context, String title, int count) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Text(
            title,
            style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(width: 8),
          Pill('$count', color: p.textMuted),
        ],
      ),
    );
  }

  Widget _jobRow(BuildContext context, Json j) {
    final p = context.palette;
    final overdue = j['late'] == true;
    final key = 'j:${j['id']}';
    final place = [text(j['address']), text(j['city'])].where((s) => s.isNotEmpty).join(', ');
    return InkWell(
      onTap: () => _select(key, _pointOf(j)),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        decoration: BoxDecoration(
          color: _selected == key ? p.primarySoft : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          children: [
            Icon(
              text(j['type']) == 'SEPTIC' ? Icons.water_drop_outlined : Icons.delete_outline,
              size: 19,
              color: overdue ? p.danger : p.textMuted,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    place.isEmpty ? _typeLabel(j) : place,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  Text(
                    '${prettyEnum(text(j['status']))}, ${text(j['collectorName']).isEmpty ? 'no collector' : text(j['collectorName'])}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: p.textMuted, fontSize: 11.5),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (overdue) Pill('Late', color: p.danger) else Text(minutesText(asInt(j['waitingMinutes'])), style: TextStyle(color: p.textMuted, fontSize: 11.5)),
          ],
        ),
      ),
    );
  }

  Widget _collectorRow(BuildContext context, Json c) {
    final p = context.palette;
    final key = 'c:${c['id']}';
    final busy = c['busy'] == true;
    return InkWell(
      onTap: () => _select(key, _pointOf(c)),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        decoration: BoxDecoration(
          color: _selected == key ? p.primarySoft : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          children: [
            Icon(Icons.local_shipping_outlined, size: 19, color: busy ? p.secondary : p.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    text(c['name']).isEmpty ? 'Collector' : text(c['name']),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  Text(
                    '${busy ? 'Busy with ${asInt(c['activeJobs'])}' : 'Free'}, seen ${agoSeconds(asInt(c['ageSeconds']))}',
                    style: TextStyle(color: p.textMuted, fontSize: 11.5),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detail(BuildContext context, Json row) {
    final p = context.palette;
    final isJob = _selected!.startsWith('j:');
    final status = text(row['status']);
    final point = _pointOf(row);
    final where = [text(row['address']), text(row['city'])].where((s) => s.isNotEmpty).join(', ');
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(p.radius),
        border: Border.all(color: p.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isJob ? _typeLabel(row) : (text(row['name']).isEmpty ? 'Collector' : text(row['name'])),
                  style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              if (isJob) StatusBadge(status: status),
              IconButton(
                tooltip: 'Close',
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() => _selected = null),
                icon: Icon(Icons.close, color: p.textMuted, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (isJob) ...[
            FactRow(label: 'Client', value: text(row['clientName']).isEmpty ? 'Unknown' : text(row['clientName'])),
            FactRow(label: 'Collector', value: text(row['collectorName']).isEmpty ? 'Not assigned' : text(row['collectorName'])),
            FactRow(label: 'Where', value: where.isEmpty ? 'No address' : where),
            if (text(row['detail']).isNotEmpty) FactRow(label: 'Kind', value: prettyEnum(text(row['detail']))),
            FactRow(label: 'Waiting', value: minutesText(asInt(row['waitingMinutes'])), tone: row['late'] == true ? p.danger : null),
            if (row['scheduledAt'] != null) FactRow(label: 'Booked for', value: displayValue(row['scheduledAt'])),
            if (point == null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('This request has no map position.', style: TextStyle(color: p.textMuted, fontSize: 12)),
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (status == 'PENDING' || status == 'ASSIGNED')
                  FilledButton.icon(
                    onPressed: () => _assign(row),
                    icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                    label: const Text('Assign collector'),
                  ),
                if (point != null)
                  OutlinedButton.icon(
                    onPressed: () => _map.moveTo(point, zoom: 16),
                    icon: const Icon(Icons.my_location, size: 18),
                    label: const Text('Show on map'),
                  ),
              ],
            ),
          ] else ...[
            FactRow(label: 'Status', value: row['busy'] == true ? 'Busy with ${asInt(row['activeJobs'])}' : 'Free'),
            FactRow(label: 'Last position', value: agoSeconds(asInt(row['ageSeconds']))),
            const SizedBox(height: 8),
            if (point != null)
              OutlinedButton.icon(
                onPressed: () => _map.moveTo(point, zoom: 16),
                icon: const Icon(Icons.my_location, size: 18),
                label: const Text('Show on map'),
              ),
          ],
        ],
      ),
    );
  }
}
