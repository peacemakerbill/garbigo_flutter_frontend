import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/features/maps/device_location.dart';
import 'package:garbigo_frontend/features/maps/garbigo_map.dart';
import 'package:garbigo_frontend/features/maps/geo_math.dart';
import 'package:garbigo_frontend/features/maps/map_models.dart';
import 'package:garbigo_frontend/features/maps/maps_api.dart';
import 'package:garbigo_frontend/features/maps/nav_launch.dart';
import 'package:garbigo_frontend/features/maps/trip_widgets.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/widgets/brand_badge.dart';

/// The collector's day on one map: every open job in the best order to visit them, the road between them, and a
/// navigation mode that follows the phone, reads out the next turn and plans again when the driver leaves the route.
class CollectorRoutePage extends ConsumerStatefulWidget {
  const CollectorRoutePage({super.key});

  @override
  ConsumerState<CollectorRoutePage> createState() => _CollectorRoutePageState();
}

class _CollectorRoutePageState extends ConsumerState<CollectorRoutePage> {
  static const double _offRouteMeters = 70;
  static const Duration _minReplanGap = Duration(seconds: 25);

  final GarbigoMapController _map = GarbigoMapController();
  StreamSubscription<DevicePosition>? _positions;
  DevicePosition? _me;
  OptimizedRouteInfo? _plan;
  String? _error;
  bool _loading = true;
  bool _navigating = false;
  bool _returnToStart = false;
  String _mode = 'driving';
  int _stepIndex = 0;
  DateTime _lastPlan = DateTime.fromMillisecondsSinceEpoch(0);
  bool _replanning = false;
  final Set<String> _arrivedAt = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _planRoute());
  }

  @override
  void dispose() {
    _positions?.cancel();
    super.dispose();
  }

  Future<void> _planRoute({bool quiet = false}) async {
    if (!quiet) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final me = _me ?? await currentPosition();
      final plan = await ref.read(mapsApiProvider).collectorRoute(me.point, returnToStart: _returnToStart, mode: _mode);
      if (!mounted) return;
      setState(() {
        _me = me;
        _plan = plan;
        _stepIndex = 0;
        _lastPlan = DateTime.now();
      });
      if (!quiet) _fitAll();
    } catch (e) {
      if (!mounted) return;
      if (!quiet) setState(() => _error = e is LocationUnavailable ? e.message : describeServiceError(e));
    } finally {
      if (mounted && !quiet) setState(() => _loading = false);
    }
  }

  void _fitAll() {
    final plan = _plan;
    _map.fit([
      if (_me != null) _me!.point,
      ...?plan?.stops.map((s) => s.point),
      ...?plan?.route?.points,
    ]);
  }

  Future<void> _startNavigation() async {
    final plan = _plan;
    if (plan == null || plan.stops.isEmpty) return;
    try {
      await ensureLocationAccess();
    } catch (e) {
      Helpers.showToast(e.toString(), isError: true);
      return;
    }
    setState(() => _navigating = true);
    _positions?.cancel();
    _positions = positionStream().listen(_onPosition, onError: (Object e) {
      Helpers.showToast(e.toString(), isError: true);
    });
  }

  void _stopNavigation() {
    _positions?.cancel();
    _positions = null;
    setState(() => _navigating = false);
    _fitAll();
  }

  void _onPosition(DevicePosition pos) {
    final plan = _plan;
    if (plan == null) return;
    var next = _stepIndex;
    final steps = plan.route?.steps ?? const <RouteStepInfo>[];
    // Move to the next step once the phone is within 25 metres of where the current step ends.
    while (next < steps.length - 1 && steps[next].points.isNotEmpty && haversineMeters(pos.point, steps[next].points.last) < 25) {
      next++;
    }
    setState(() {
      _me = pos;
      _stepIndex = next;
    });
    _map.follow(pos.point, bearing: pos.heading ?? 0);

    final line = plan.route?.points ?? const <LatLng>[];
    final off = offRouteMeters(line, pos.point);
    if (line.isNotEmpty && off > _offRouteMeters && !_replanning && DateTime.now().difference(_lastPlan) > _minReplanGap) {
      _replanning = true;
      _planRoute(quiet: true).whenComplete(() => _replanning = false);
    }
    // The stop being reached drops off the list when the phone gets within 40 metres of it.
    final target = plan.stops.isEmpty ? null : plan.stops.first;
    if (target != null && haversineMeters(pos.point, target.point) < 40 && _arrivedAt.add(target.id)) {
      Helpers.showToast('Arrived at ${target.label.isEmpty ? 'the stop' : target.label}.');
    }
  }

  List<MapMarker> get _markers => [
        if (_me != null) MapMarker(id: 'me', point: _me!.point, label: 'You', kind: MarkerKind.me),
        for (final s in _plan?.stops ?? const <StopInfo>[])
          MapMarker(id: 'stop-${s.id}', point: s.point, label: s.label, kind: MarkerKind.stop, order: s.order),
      ];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final route = _plan?.route;
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.surface,
        foregroundColor: p.textStrong,
        elevation: 0,
        title: const Text("Today's route"),
        actions: [
          IconButton(tooltip: 'Plan again', onPressed: _loading ? null : _planRoute, icon: const Icon(Icons.refresh)),
          const BrandBadge.appBar(),
        ],
      ),
      body: Column(
        children: [
          if (_navigating) _hud(context),
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: GarbigoMap(
                    controller: _map,
                    markers: _markers,
                    routes: route == null || route.points.length < 2
                        ? const []
                        : [MapRoute(points: route.points, estimated: route.estimated)],
                    showMyLocation: true,
                  ),
                ),
                if (_loading) const Positioned(top: 12, left: 12, right: 12, child: LinearProgressIndicator()),
                Positioned(
                  right: 12,
                  top: 12,
                  child: Column(
                    children: [
                      MapFab(icon: Icons.center_focus_strong_outlined, tooltip: 'Show the whole route', onPressed: _fitAll),
                      const SizedBox(height: 8),
                      MapFab(
                        icon: Icons.keyboard_return,
                        tooltip: 'Return to start',
                        active: _returnToStart,
                        onPressed: () {
                          setState(() => _returnToStart = !_returnToStart);
                          _planRoute();
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          MapSheet(maxHeight: _navigating ? 200 : 360, child: _sheet(context)),
        ],
      ),
    );
  }

  Widget _hud(BuildContext context) {
    final p = context.palette;
    final steps = _plan?.route?.steps ?? const <RouteStepInfo>[];
    final step = steps.isEmpty ? null : steps[_stepIndex.clamp(0, steps.length - 1)];
    return Container(
      color: p.hero,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Icon(maneuverIcon(step?.maneuver ?? ''), color: p.onHero, size: 36),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  step?.instruction ?? 'Follow the route',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: p.onHero, fontWeight: FontWeight.w700, fontSize: 16),
                ),
                if (step != null)
                  Text(
                    'In ${formatDistance(step.meters)}',
                    style: TextStyle(color: p.onHero.withValues(alpha: 0.75), fontSize: 13),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sheet(BuildContext context) {
    final p = context.palette;
    if (_error != null) {
      return Text(_error!, style: TextStyle(color: p.danger));
    }
    final plan = _plan;
    if (plan == null) return Text('Planning your route...', style: TextStyle(color: p.textMuted));
    if (plan.stops.isEmpty) {
      return Text(
        'No open jobs have a map location. Accepted and started jobs appear here in the best order to visit them.',
        style: TextStyle(color: p.textMuted, height: 1.4),
      );
    }
    final route = plan.route;
    final dest = plan.stops.last.point;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (route != null) TripSummary(meters: route.meters, seconds: route.seconds, estimated: route.estimated),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (!_navigating)
              FilledButton.icon(
                onPressed: _startNavigation,
                icon: const Icon(Icons.navigation, size: 18),
                label: const Text('Start navigation'),
              )
            else
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: p.danger),
                onPressed: _stopNavigation,
                icon: const Icon(Icons.stop_circle_outlined, size: 18),
                label: const Text('End navigation'),
              ),
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'driving', icon: Icon(Icons.directions_car_outlined)),
                ButtonSegment(value: 'bicycling', icon: Icon(Icons.directions_bike)),
                ButtonSegment(value: 'walking', icon: Icon(Icons.directions_walk)),
              ],
              selected: {_mode},
              onSelectionChanged: (s) {
                setState(() => _mode = s.first);
                _planRoute();
              },
            ),
          ],
        ),
        if (!_navigating) ...[
          const SizedBox(height: 12),
          NavButtons(links: route?.links.google != null ? route!.links : linksTo(dest, from: _me?.point, mode: _mode)),
          const SizedBox(height: 14),
          Text('Stops in order', style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          for (final s in plan.stops)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                radius: 14,
                backgroundColor: p.warning,
                child: Text('${s.order}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
              ),
              title: Text(s.label.isEmpty ? 'Stop ${s.order}' : s.label, style: TextStyle(color: p.textStrong)),
              subtitle: Text(
                '${formatDistance(s.legMeters)} from the last point, ${formatDuration(s.legSeconds)}',
                style: TextStyle(color: p.textMuted, fontSize: 12),
              ),
              onTap: () => _map.moveTo(s.point, zoom: 16),
            ),
        ],
      ],
    );
  }
}
