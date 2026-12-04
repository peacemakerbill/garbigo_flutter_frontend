import 'package:latlong2/latlong.dart';

double? _num(dynamic v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);
int _int(dynamic v) => v is num ? v.round() : (v is String ? int.tryParse(v) ?? 0 : 0);
String _str(dynamic v) => v == null ? '' : v.toString();

/// A pin on the map.
class MapMarker {
  const MapMarker({
    required this.id,
    required this.point,
    this.label = '',
    this.kind = MarkerKind.place,
    this.order,
    this.onTap,
  });

  final String id;
  final LatLng point;
  final String label;
  final MarkerKind kind;

  /// Stop number for route markers, starting at 1.
  final int? order;

  /// Called when the marker is tapped. Used by the admin live map to open a job or a collector.
  final void Function()? onTap;
}

/// collectorBusy is a collector who is carrying a job, jobLate is an open job that has waited too long.
enum MarkerKind { me, collector, collectorBusy, destination, stop, jobLate, place }

/// A line on the map.
class MapRoute {
  const MapRoute({required this.points, this.estimated = false});

  final List<LatLng> points;

  /// True when the provider could not route and the line is straight.
  final bool estimated;
}

class PlaceHit {
  const PlaceHit({
    required this.placeId,
    required this.title,
    required this.subtitle,
    this.point,
    this.provider = '',
  });

  factory PlaceHit.fromJson(Map<String, dynamic> j) {
    final lat = _num(j['lat']);
    final lng = _num(j['lng']);
    return PlaceHit(
      placeId: _str(j['placeId']),
      title: _str(j['title']).isEmpty ? _str(j['description']) : _str(j['title']),
      subtitle: _str(j['subtitle']),
      point: lat != null && lng != null ? LatLng(lat, lng) : null,
      provider: _str(j['provider']),
    );
  }

  final String placeId;
  final String title;
  final String subtitle;

  /// Present when the provider already knows the coordinates (OpenStreetMap does, Google needs a details call).
  final LatLng? point;
  final String provider;
}

class PlaceInfo {
  const PlaceInfo({
    required this.placeId,
    required this.name,
    required this.address,
    required this.city,
    required this.point,
  });

  factory PlaceInfo.fromJson(Map<String, dynamic> j) => PlaceInfo(
        placeId: _str(j['placeId']),
        name: _str(j['name']),
        address: _str(j['address']),
        city: _str(j['city']),
        point: LatLng(_num(j['lat']) ?? 0, _num(j['lng']) ?? 0),
      );

  final String placeId;
  final String name;
  final String address;
  final String city;
  final LatLng point;
}

class NavLinks {
  const NavLinks({this.google, this.waze, this.apple, this.geo});

  factory NavLinks.fromJson(Map<String, dynamic>? j) => j == null
      ? const NavLinks()
      : NavLinks(
          google: j['google'] as String?,
          waze: j['waze'] as String?,
          apple: j['apple'] as String?,
          geo: j['geo'] as String?,
        );

  final String? google;
  final String? waze;
  final String? apple;
  final String? geo;
}

class RouteStepInfo {
  const RouteStepInfo({
    required this.instruction,
    required this.maneuver,
    required this.meters,
    required this.seconds,
    required this.points,
  });

  factory RouteStepInfo.fromJson(Map<String, dynamic> j, List<LatLng> Function(String?) decode) => RouteStepInfo(
        instruction: _str(j['instruction']),
        maneuver: _str(j['maneuver']),
        meters: _int(j['distanceMeters']),
        seconds: _int(j['durationSeconds']),
        points: decode(j['polyline'] as String?),
      );

  final String instruction;
  final String maneuver;
  final int meters;
  final int seconds;
  final List<LatLng> points;
}

class RouteInfo {
  const RouteInfo({
    required this.provider,
    required this.meters,
    required this.seconds,
    required this.points,
    required this.steps,
    required this.legMeters,
    required this.legSeconds,
    required this.links,
    required this.estimated,
  });

  factory RouteInfo.fromJson(Map<String, dynamic> j, List<LatLng> Function(String?) decode) {
    final legs = (j['legs'] as List? ?? const []).whereType<Map>().toList();
    return RouteInfo(
      provider: _str(j['provider']),
      meters: _int(j['distanceMeters']),
      seconds: _int(j['durationSeconds']),
      points: decode(j['polyline'] as String?),
      steps: (j['steps'] as List? ?? const [])
          .whereType<Map>()
          .map((s) => RouteStepInfo.fromJson(Map<String, dynamic>.from(s), decode))
          .toList(),
      legMeters: legs.map((l) => _int(l['distanceMeters'])).toList(),
      legSeconds: legs.map((l) => _int(l['durationSeconds'])).toList(),
      links: NavLinks.fromJson(j['links'] is Map ? Map<String, dynamic>.from(j['links'] as Map) : null),
      estimated: j['estimated'] == true,
    );
  }

  final String provider;
  final int meters;
  final int seconds;
  final List<LatLng> points;
  final List<RouteStepInfo> steps;
  final List<int> legMeters;
  final List<int> legSeconds;
  final NavLinks links;
  final bool estimated;
}

class StopInfo {
  const StopInfo({
    required this.order,
    required this.id,
    required this.label,
    required this.point,
    required this.legMeters,
    required this.legSeconds,
  });

  factory StopInfo.fromJson(Map<String, dynamic> j) => StopInfo(
        order: _int(j['order']),
        id: _str(j['id']),
        label: _str(j['label']),
        point: LatLng(_num(j['lat']) ?? 0, _num(j['lng']) ?? 0),
        legMeters: _int(j['legDistanceMeters']),
        legSeconds: _int(j['legDurationSeconds']),
      );

  final int order;
  final String id;
  final String label;
  final LatLng point;
  final int legMeters;
  final int legSeconds;
}

class OptimizedRouteInfo {
  const OptimizedRouteInfo({required this.provider, required this.stops, required this.route});

  factory OptimizedRouteInfo.fromJson(Map<String, dynamic> j, List<LatLng> Function(String?) decode) =>
      OptimizedRouteInfo(
        provider: _str(j['provider']),
        stops: (j['stops'] as List? ?? const [])
            .whereType<Map>()
            .map((s) => StopInfo.fromJson(Map<String, dynamic>.from(s)))
            .toList(),
        route: j['route'] is Map ? RouteInfo.fromJson(Map<String, dynamic>.from(j['route'] as Map), decode) : null,
      );

  final String provider;
  final List<StopInfo> stops;
  final RouteInfo? route;
}

class EtaInfo {
  const EtaInfo({
    required this.known,
    this.meters,
    this.seconds,
    this.collector,
    this.destination,
    this.points = const [],
    this.provider = '',
  });

  factory EtaInfo.fromJson(Map<String, dynamic> j, List<LatLng> Function(String?) decode) {
    LatLng? point(dynamic v) {
      if (v is! Map) return null;
      final lat = _num(v['lat']);
      final lng = _num(v['lng']);
      return lat == null || lng == null ? null : LatLng(lat, lng);
    }

    return EtaInfo(
      known: j['collectorLocationKnown'] == true,
      meters: j['distanceMeters'] == null ? null : _int(j['distanceMeters']),
      seconds: j['durationSeconds'] == null ? null : _int(j['durationSeconds']),
      collector: point(j['collector']),
      destination: point(j['destination']),
      points: decode(j['polyline'] as String?),
      provider: _str(j['provider']),
    );
  }

  final bool known;
  final int? meters;
  final int? seconds;
  final LatLng? collector;
  final LatLng? destination;
  final List<LatLng> points;
  final String provider;
}

class MapsStatusInfo {
  const MapsStatusInfo({required this.googleConfigured, required this.provider, required this.osmFallback});

  factory MapsStatusInfo.fromJson(Map<String, dynamic> j) => MapsStatusInfo(
        googleConfigured: j['googleConfigured'] == true,
        provider: _str(j['provider']),
        osmFallback: j['osmFallback'] == true,
      );

  final bool googleConfigured;
  final String provider;
  final bool osmFallback;
}
