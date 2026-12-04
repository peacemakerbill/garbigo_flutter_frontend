import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/features/auth/providers/user_provider.dart';
import 'package:garbigo_frontend/features/maps/device_location.dart';
import 'package:garbigo_frontend/features/maps/garbigo_map.dart';
import 'package:garbigo_frontend/features/maps/map_models.dart';
import 'package:garbigo_frontend/features/maps/maps_api.dart';
import 'package:garbigo_frontend/features/maps/nav_launch.dart';
import 'package:garbigo_frontend/features/maps/trip_widgets.dart';
import 'package:garbigo_frontend/features/messenger/chat_launcher.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/widgets/brand_badge.dart';

/// Opens the map for one pickup or septic request.
///
/// A client sees where the collector is, how far away they are and when they arrive, refreshed every 15 seconds.
/// A collector or staff member sees the way from where they are to the pickup, with the turns, and can hand the trip
/// to Google Maps or Waze.
void openRequestMap(BuildContext context, Map<String, dynamic> request) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => RequestMapPage(request: request)));
}

LatLng? requestPoint(Map<String, dynamic> request) {
  final location = request['location'];
  if (location is! Map) return null;
  final lat = location['latitude'];
  final lng = location['longitude'];
  if (lat is num && lng is num) return LatLng(lat.toDouble(), lng.toDouble());
  return null;
}

class RequestMapPage extends ConsumerStatefulWidget {
  const RequestMapPage({super.key, required this.request});

  final Map<String, dynamic> request;

  @override
  ConsumerState<RequestMapPage> createState() => _RequestMapPageState();
}

class _RequestMapPageState extends ConsumerState<RequestMapPage> {
  final GarbigoMapController _map = GarbigoMapController();
  Timer? _refresh;
  DevicePosition? _me;
  RouteInfo? _route;
  EtaInfo? _eta;
  String? _error;
  bool _loading = true;
  String _mode = 'driving';

  String get _id => (widget.request['id'] ?? '').toString();
  LatLng? get _destination => requestPoint(widget.request);

  bool get _isClient {
    final me = ref.read(userProvider).user;
    return me != null && me.id == (widget.request['clientId'] ?? '').toString();
  }

  bool get _hasCollector => (widget.request['collectorId'] ?? '').toString().isNotEmpty;

  /// A client follows their collector. Everyone else gets directions.
  bool get _tracking => _isClient && _hasCollector;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _refresh?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final destination = _destination;
    if (destination == null) {
      setState(() {
        _loading = false;
        _error = 'This request has no map location yet.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (_tracking) {
        await _loadEta();
        _refresh?.cancel();
        _refresh = Timer.periodic(const Duration(seconds: 15), (_) => _loadEta(quiet: true));
      } else {
        await _loadDirections();
      }
    } catch (e) {
      if (mounted) setState(() => _error = e is LocationUnavailable ? e.message : describeServiceError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
    _fit();
  }

  Future<void> _loadEta({bool quiet = false}) async {
    try {
      final eta = await ref.read(mapsApiProvider).eta(_id);
      if (!mounted) return;
      setState(() => _eta = eta);
      if (quiet) _fit();
    } catch (e) {
      if (!quiet) rethrow;
    }
  }

  Future<void> _loadDirections() async {
    final me = await currentPosition();
    final route = await ref.read(mapsApiProvider).directionsToRequest(_id, me.point, mode: _mode);
    if (!mounted) return;
    setState(() {
      _me = me;
      _route = route;
    });
  }

  void _fit() {
    final points = <LatLng>[
      if (_destination != null) _destination!,
      if (_me != null) _me!.point,
      if (_eta?.collector != null) _eta!.collector!,
      ...?_route?.points,
    ];
    _map.fit(points);
  }

  Future<void> _setMode(String mode) async {
    if (mode == _mode) return;
    setState(() => _mode = mode);
    await _load();
  }

  List<MapMarker> get _markers {
    final d = _destination;
    return [
      if (d != null) MapMarker(id: 'dest', point: d, label: 'Pickup', kind: MarkerKind.destination),
      if (_me != null) MapMarker(id: 'me', point: _me!.point, label: 'You', kind: MarkerKind.me),
      if (_eta?.collector != null) MapMarker(id: 'collector', point: _eta!.collector!, label: 'Collector', kind: MarkerKind.collector),
    ];
  }

  List<MapRoute> get _routes {
    if (_tracking) {
      final pts = _eta?.points ?? const <LatLng>[];
      return pts.length > 1 ? [MapRoute(points: pts)] : const [];
    }
    final r = _route;
    return r == null ? const [] : [MapRoute(points: r.points, estimated: r.estimated)];
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final d = _destination;
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.surface,
        foregroundColor: p.textStrong,
        elevation: 0,
        title: Text(_tracking ? 'Track your collector' : 'Directions'),
        actions: [
          IconButton(tooltip: 'Refresh', onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh)),
          const BrandBadge.appBar(),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: GarbigoMap(
                    controller: _map,
                    center: d ?? const LatLng(-1.2921, 36.8219),
                    zoom: 14,
                    markers: _markers,
                    routes: _routes,
                    showMyLocation: !_tracking,
                  ),
                ),
                if (_loading) const Positioned(top: 12, left: 12, right: 12, child: LinearProgressIndicator()),
                Positioned(
                  right: 12,
                  top: 12,
                  child: Column(
                    children: [
                      MapFab(icon: Icons.center_focus_strong_outlined, tooltip: 'Show everything', onPressed: _fit),
                      if (!_tracking) ...[
                        const SizedBox(height: 8),
                        MapFab(
                          icon: Icons.directions_car_outlined,
                          tooltip: 'Driving',
                          active: _mode == 'driving',
                          onPressed: () => _setMode('driving'),
                        ),
                        const SizedBox(height: 8),
                        MapFab(
                          icon: Icons.directions_walk,
                          tooltip: 'Walking',
                          active: _mode == 'walking',
                          onPressed: () => _setMode('walking'),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          MapSheet(child: _sheet(context)),
        ],
      ),
    );
  }

  Widget _sheet(BuildContext context) {
    final p = context.palette;
    final d = _destination;
    if (_error != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_error!, style: TextStyle(color: p.danger)),
          const SizedBox(height: 10),
          if (d != null) NavButtons(links: linksTo(d, from: _me?.point, mode: _mode)),
        ],
      );
    }
    if (_tracking) return _trackingSheet(context);
    final r = _route;
    if (r == null) {
      return Text('Finding the best route...', style: TextStyle(color: p.textMuted));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TripSummary(meters: r.meters, seconds: r.seconds, estimated: r.estimated),
        const SizedBox(height: 12),
        NavButtons(links: r.links.google == null && d != null ? linksTo(d, from: _me?.point, mode: _mode) : r.links),
        if (r.steps.isNotEmpty) ...[
          const SizedBox(height: 12),
          StepList(steps: r.steps.take(8).toList()),
        ],
      ],
    );
  }

  Widget _trackingSheet(BuildContext context) {
    final p = context.palette;
    final eta = _eta;
    final d = _destination;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (eta == null)
          Text('Looking for your collector...', style: TextStyle(color: p.textMuted))
        else if (!eta.known)
          Row(
            children: [
              Icon(Icons.location_off_outlined, color: p.warning),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Your collector has not shared a live location yet. You will see them here once they are on the way.',
                  style: TextStyle(color: p.textStrong, height: 1.35),
                ),
              ),
            ],
          )
        else
          TripSummary(
            meters: eta.meters ?? 0,
            seconds: eta.seconds ?? 0,
            title: 'Your collector is on the way',
          ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: () => openChatWith(context, ref, userId: (widget.request['collectorId'] ?? '').toString()),
              icon: Icon(Icons.chat_bubble_outline, size: 18, color: p.primary),
              label: const Text('Message collector'),
            ),
            if (d != null)
              OutlinedButton.icon(
                onPressed: () => openLink(linksTo(d).google),
                icon: Icon(Icons.map_outlined, size: 18, color: p.primary),
                label: const Text('Open pickup in Maps'),
              ),
          ],
        ),
      ],
    );
  }
}
