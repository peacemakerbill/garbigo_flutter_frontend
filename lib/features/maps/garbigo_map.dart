import 'package:flutter_map/flutter_map.dart';
import 'package:garbigo_frontend/core/config/app_config.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/features/maps/google_maps_loader.dart';
import 'package:garbigo_frontend/features/maps/map_models.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gm;
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Moves the camera of a [GarbigoMap] from outside the widget.
class GarbigoMapController {
  void Function(LatLng point, double? zoom)? _moveTo;
  void Function(List<LatLng> points)? _fit;
  void Function(LatLng point, double bearing, double zoom)? _follow;

  void moveTo(LatLng point, {double? zoom}) => _moveTo?.call(point, zoom);

  /// Zooms so every point is visible.
  void fit(List<LatLng> points) => _fit?.call(points);

  /// Centres on a moving point, turns the map to the heading and zooms in, like a navigation view.
  void follow(LatLng point, {double bearing = 0, double zoom = 17}) => _follow?.call(point, bearing, zoom);
}

/// One map for the whole app. It draws Google Maps where a key is set and the platform supports it, and
/// OpenStreetMap everywhere else, so the same page works with or without a Google key.
class GarbigoMap extends StatefulWidget {
  const GarbigoMap({
    super.key,
    this.controller,
    this.center = const LatLng(-1.2921, 36.8219),
    this.zoom = 13,
    this.markers = const [],
    this.routes = const [],
    this.showMyLocation = true,
    this.onTap,
    this.onLongPress,
    this.padding = const EdgeInsets.all(48),
    this.lite = false,
  });

  final GarbigoMapController? controller;
  final LatLng center;
  final double zoom;
  final List<MapMarker> markers;
  final List<MapRoute> routes;
  final bool showMyLocation;
  final void Function(LatLng point)? onTap;
  final void Function(LatLng point)? onLongPress;
  final EdgeInsets padding;

  /// Small static previews, such as a place in a chat bubble, always use OpenStreetMap so a list of them stays light.
  final bool lite;

  @override
  State<GarbigoMap> createState() => _GarbigoMapState();
}

class _GarbigoMapState extends State<GarbigoMap> {
  final MapController _osm = MapController();
  gm.GoogleMapController? _google;
  bool _osmReady = false;
  bool? _googleLoaded;

  bool get _wantGoogle => AppConfig.useGoogleMap && !widget.lite;

  @override
  void initState() {
    super.initState();
    _bind();
    if (_wantGoogle) {
      loadGoogleMaps(AppConfig.googleMapsKey).then((ok) {
        if (mounted) setState(() => _googleLoaded = ok);
      });
    }
  }

  @override
  void didUpdateWidget(covariant GarbigoMap old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) _bind();
  }

  void _bind() {
    final c = widget.controller;
    if (c == null) return;
    c._moveTo = (point, zoom) {
      if (_usingGoogle) {
        _google?.animateCamera(zoom == null
            ? gm.CameraUpdate.newLatLng(_g(point))
            : gm.CameraUpdate.newLatLngZoom(_g(point), zoom));
      } else if (_osmReady) {
        _osm.move(point, zoom ?? _osm.camera.zoom);
      }
    };
    c._fit = (points) {
      if (points.isEmpty) return;
      if (points.length == 1) return c.moveTo(points.first, zoom: 15);
      if (_usingGoogle) {
        _google?.animateCamera(gm.CameraUpdate.newLatLngBounds(_gBounds(points), widget.padding.left));
      } else if (_osmReady) {
        _osm.fitCamera(CameraFit.bounds(bounds: LatLngBounds.fromPoints(points), padding: widget.padding));
      }
    };
    c._follow = (point, bearing, zoom) {
      if (_usingGoogle) {
        _google?.animateCamera(gm.CameraUpdate.newCameraPosition(
            gm.CameraPosition(target: _g(point), zoom: zoom, bearing: bearing, tilt: 45)));
      } else if (_osmReady) {
        _osm.moveAndRotate(point, zoom, -bearing);
      }
    };
  }

  bool get _usingGoogle => _wantGoogle && _googleLoaded == true;

  gm.LatLng _g(LatLng p) => gm.LatLng(p.latitude, p.longitude);

  gm.LatLngBounds _gBounds(List<LatLng> points) {
    var south = points.first.latitude, north = south;
    var west = points.first.longitude, east = west;
    for (final p in points) {
      if (p.latitude < south) south = p.latitude;
      if (p.latitude > north) north = p.latitude;
      if (p.longitude < west) west = p.longitude;
      if (p.longitude > east) east = p.longitude;
    }
    return gm.LatLngBounds(southwest: gm.LatLng(south, west), northeast: gm.LatLng(north, east));
  }

  @override
  void dispose() {
    _google?.dispose();
    _osm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_wantGoogle && _googleLoaded == null) {
      return Center(child: CircularProgressIndicator(color: context.palette.primary));
    }
    return _usingGoogle ? _buildGoogle(context) : _buildOsm(context);
  }

  // Google Maps

  static double _hue(MarkerKind k) => switch (k) {
        MarkerKind.me => gm.BitmapDescriptor.hueAzure,
        MarkerKind.collector => gm.BitmapDescriptor.hueGreen,
        MarkerKind.collectorBusy => gm.BitmapDescriptor.hueCyan,
        MarkerKind.destination => gm.BitmapDescriptor.hueRed,
        MarkerKind.stop => gm.BitmapDescriptor.hueOrange,
        MarkerKind.jobLate => gm.BitmapDescriptor.hueRed,
        MarkerKind.place => gm.BitmapDescriptor.hueViolet,
      };

  Widget _buildGoogle(BuildContext context) {
    final p = context.palette;
    return gm.GoogleMap(
      initialCameraPosition: gm.CameraPosition(target: _g(widget.center), zoom: widget.zoom),
      onMapCreated: (c) => _google = c,
      myLocationEnabled: widget.showMyLocation,
      myLocationButtonEnabled: false,
      zoomControlsEnabled: false,
      mapToolbarEnabled: false,
      compassEnabled: true,
      onTap: widget.onTap == null ? null : (g) => widget.onTap!(LatLng(g.latitude, g.longitude)),
      onLongPress: widget.onLongPress == null ? null : (g) => widget.onLongPress!(LatLng(g.latitude, g.longitude)),
      markers: {
        for (final m in widget.markers)
          gm.Marker(
            markerId: gm.MarkerId(m.id),
            position: _g(m.point),
            icon: gm.BitmapDescriptor.defaultMarkerWithHue(_hue(m.kind)),
            onTap: m.onTap,
            infoWindow: gm.InfoWindow(title: m.order != null ? '${m.order}. ${m.label}' : m.label),
          ),
      },
      polylines: {
        for (var i = 0; i < widget.routes.length; i++)
          gm.Polyline(
            polylineId: gm.PolylineId('route-$i'),
            points: [for (final pt in widget.routes[i].points) _g(pt)],
            color: p.primary,
            width: 6,
            patterns: widget.routes[i].estimated ? [gm.PatternItem.dash(18), gm.PatternItem.gap(12)] : const [],
            jointType: gm.JointType.round,
            startCap: gm.Cap.roundCap,
            endCap: gm.Cap.roundCap,
          ),
      },
    );
  }

  // OpenStreetMap

  Widget _buildOsm(BuildContext context) {
    final p = context.palette;
    return FlutterMap(
      mapController: _osm,
      options: MapOptions(
        initialCenter: widget.center,
        initialZoom: widget.zoom,
        onMapReady: () => _osmReady = true,
        onTap: widget.onTap == null ? null : (_, point) => widget.onTap!(point),
        onLongPress: widget.onLongPress == null ? null : (_, point) => widget.onLongPress!(point),
        interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.garbigo.frontend',
          tileProvider: NetworkTileProvider(),
        ),
        for (final r in widget.routes)
          if (r.points.length > 1)
            PolylineLayer(polylines: [
              Polyline(
                points: r.points,
                strokeWidth: 6,
                color: r.estimated ? p.primary.withValues(alpha: 0.55) : p.primary,
                borderStrokeWidth: 2,
                borderColor: Colors.white,
              ),
            ]),
        MarkerLayer(markers: [for (final m in widget.markers) _osmMarker(context, m)]),
        ExpandableAttributionLayer(
          alignment: Alignment.bottomLeft,
          expandedBuilder: (_) => GestureDetector(
            onTap: () => launchUrl(
              Uri.parse('https://www.openstreetmap.org/copyright'),
              mode: LaunchMode.externalApplication,
            ),
            child: const Text('\u00a9 OpenStreetMap contributors'),
          ),
        ),
      ],
    );
  }

  Marker _osmMarker(BuildContext context, MapMarker m) {
    final p = context.palette;
    final (color, icon) = switch (m.kind) {
      MarkerKind.me => (p.secondary, Icons.my_location),
      MarkerKind.collector => (p.primary, Icons.local_shipping),
      MarkerKind.collectorBusy => (p.secondary, Icons.local_shipping),
      MarkerKind.destination => (p.danger, Icons.place),
      MarkerKind.stop => (p.warning, Icons.circle),
      MarkerKind.jobLate => (p.danger, Icons.place),
      MarkerKind.place => (p.tertiary, Icons.place),
    };
    final numbered = m.kind == MarkerKind.stop && m.order != null;
    final pin = m.kind == MarkerKind.destination || m.kind == MarkerKind.jobLate;
    final inner = Tooltip(
        message: m.label,
        child: numbered
            ? DecoratedBox(
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: Center(
                  child: Text(
                    '${m.order}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                ),
              )
            : Icon(icon, color: color, size: pin ? 44 : 32),
      );
    return Marker(
      point: m.point,
      width: 44,
      height: 44,
      alignment: pin || m.kind == MarkerKind.place ? Alignment.topCenter : Alignment.center,
      child: m.onTap == null
          ? inner
          : GestureDetector(behavior: HitTestBehavior.opaque, onTap: m.onTap, child: inner),
    );
  }
}

/// Where the phone is now, or null when it cannot say.
@immutable
class DevicePosition {
  const DevicePosition(this.point, {this.accuracy, this.heading});

  final LatLng point;
  final double? accuracy;
  final double? heading;
}

/// A small round button that floats over a map.
class MapFab extends StatelessWidget {
  const MapFab({super.key, required this.icon, required this.onPressed, this.tooltip, this.active = false});

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: active ? p.primary : p.surface,
      shape: CircleBorder(side: BorderSide(color: p.outline)),
      elevation: 0,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, color: active ? p.onPrimary : p.textStrong),
      ),
    );
  }
}
