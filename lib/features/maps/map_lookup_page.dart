import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/features/maps/device_location.dart';
import 'package:garbigo_frontend/features/maps/garbigo_map.dart';
import 'package:garbigo_frontend/features/maps/map_models.dart';
import 'package:garbigo_frontend/features/maps/maps_api.dart';
import 'package:garbigo_frontend/features/maps/nav_launch.dart';
import 'package:garbigo_frontend/features/maps/place_search_field.dart';
import 'package:garbigo_frontend/features/maps/trip_widgets.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

/// Look up any address, tap or long press the map to read the address at that point, and get a route to it from
/// where you are. Open to every signed in role.
class MapLookupPage extends ConsumerStatefulWidget {
  const MapLookupPage({super.key});

  @override
  ConsumerState<MapLookupPage> createState() => _MapLookupPageState();
}

class _MapLookupPageState extends ConsumerState<MapLookupPage> {
  final GarbigoMapController _map = GarbigoMapController();
  DevicePosition? _me;
  PlaceInfo? _place;
  RouteInfo? _route;
  bool _busy = false;
  String? _error;

  Future<void> _locateMe() async {
    try {
      final me = await currentPosition();
      if (!mounted) return;
      setState(() => _me = me);
      _map.moveTo(me.point, zoom: 15);
    } catch (e) {
      Helpers.showToast(e.toString(), isError: true);
    }
  }

  void _select(PlaceInfo place) {
    setState(() {
      _place = place;
      _route = null;
      _error = null;
    });
    _map.moveTo(place.point, zoom: 16);
  }

  Future<void> _pickPoint(LatLng point) async {
    setState(() {
      _busy = true;
      _error = null;
      _route = null;
    });
    try {
      final found = await ref.read(mapsApiProvider).reverse(point);
      if (!mounted) return;
      _select(found ?? PlaceInfo(placeId: '', name: 'Dropped pin', address: '', city: '', point: point));
    } catch (e) {
      if (mounted) {
        setState(() {
          _place = PlaceInfo(placeId: '', name: 'Dropped pin', address: '', city: '', point: point);
          _error = describeServiceError(e);
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _findRoute() async {
    final place = _place;
    if (place == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final me = _me ?? await currentPosition();
      final route = await ref.read(mapsApiProvider).directions(me.point, place.point);
      if (!mounted) return;
      setState(() {
        _me = me;
        _route = route;
      });
      _map.fit([me.point, place.point, ...route.points]);
    } catch (e) {
      if (mounted) setState(() => _error = e is LocationUnavailable ? e.message : describeServiceError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final place = _place;
    return Stack(
      children: [
        Positioned.fill(
          child: GarbigoMap(
            controller: _map,
            markers: [
              if (_me != null) MapMarker(id: 'me', point: _me!.point, label: 'You', kind: MarkerKind.me),
              if (place != null) MapMarker(id: 'place', point: place.point, label: place.name, kind: MarkerKind.destination),
            ],
            routes: _route == null ? const [] : [MapRoute(points: _route!.points, estimated: _route!.estimated)],
            onTap: _pickPoint,
            onLongPress: _pickPoint,
          ),
        ),
        Positioned(
          top: 12,
          left: 12,
          right: 68,
          child: PlaceSearchField(near: _me?.point, onPicked: _select),
        ),
        Positioned(
          top: 12,
          right: 12,
          child: MapFab(icon: Icons.my_location, tooltip: 'My location', onPressed: _locateMe),
        ),
        if (_busy) const Positioned(top: 0, left: 0, right: 0, child: LinearProgressIndicator()),
        if (place != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: MapSheet(
              maxHeight: 340,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    place.name.isEmpty ? 'Selected place' : place.name,
                    style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontWeight: FontWeight.w800, fontSize: 18),
                  ),
                  if (place.address.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(place.address, style: TextStyle(color: p.textMuted, height: 1.35)),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '${place.point.latitude.toStringAsFixed(5)}, ${place.point.longitude.toStringAsFixed(5)}',
                      style: TextStyle(color: p.textMuted, fontSize: 12),
                    ),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(_error!, style: TextStyle(color: p.danger)),
                    ),
                  const SizedBox(height: 12),
                  if (_route != null) ...[
                    TripSummary(meters: _route!.meters, seconds: _route!.seconds, estimated: _route!.estimated),
                    const SizedBox(height: 12),
                    NavButtons(links: _route!.links.google != null ? _route!.links : linksTo(place.point, from: _me?.point)),
                  ] else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: _busy ? null : _findRoute,
                          icon: const Icon(Icons.directions, size: 18),
                          label: const Text('Directions'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => openLink(linksTo(place.point, from: _me?.point).google),
                          icon: Icon(Icons.open_in_new, size: 18, color: p.primary),
                          label: const Text('Open in Google Maps'),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
