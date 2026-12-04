import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart' show LatLngBounds;
import 'package:latlong2/latlong.dart';

/// Decodes a Google encoded polyline. The Garbigo maps service always answers with five digits of precision,
/// whichever provider drew the route, so this one decoder covers every route.
List<LatLng> decodePolyline(String? encoded) {
  if (encoded == null || encoded.isEmpty) return const [];
  final points = <LatLng>[];
  var index = 0;
  var lat = 0;
  var lng = 0;
  while (index < encoded.length) {
    var shift = 0;
    var result = 0;
    int byte;
    do {
      byte = encoded.codeUnitAt(index++) - 63;
      result |= (byte & 0x1f) << shift;
      shift += 5;
    } while (byte >= 0x20 && index < encoded.length);
    lat += (result & 1) != 0 ? ~(result >> 1) : (result >> 1);

    shift = 0;
    result = 0;
    do {
      byte = encoded.codeUnitAt(index++) - 63;
      result |= (byte & 0x1f) << shift;
      shift += 5;
    } while (byte >= 0x20 && index < encoded.length);
    lng += (result & 1) != 0 ? ~(result >> 1) : (result >> 1);

    points.add(LatLng(lat / 1e5, lng / 1e5));
  }
  return points;
}

const double _earthRadiusMeters = 6371000;

double _rad(double degrees) => degrees * math.pi / 180;
double _deg(double radians) => radians * 180 / math.pi;

/// Straight line distance between two points, in metres.
double haversineMeters(LatLng a, LatLng b) {
  final dLat = _rad(b.latitude - a.latitude);
  final dLng = _rad(b.longitude - a.longitude);
  final h = math.pow(math.sin(dLat / 2), 2) +
      math.cos(_rad(a.latitude)) * math.cos(_rad(b.latitude)) * math.pow(math.sin(dLng / 2), 2);
  return 2 * _earthRadiusMeters * math.asin(math.min(1, math.sqrt(h)));
}

/// Compass heading from a to b in degrees, 0 is north.
double bearingDegrees(LatLng a, LatLng b) {
  final lat1 = _rad(a.latitude);
  final lat2 = _rad(b.latitude);
  final dLng = _rad(b.longitude - a.longitude);
  final y = math.sin(dLng) * math.cos(lat2);
  final x = math.cos(lat1) * math.sin(lat2) - math.sin(lat1) * math.cos(lat2) * math.cos(dLng);
  return (_deg(math.atan2(y, x)) + 360) % 360;
}

/// "850 m", "4.2 km", "38 km".
String formatDistance(num meters) {
  if (meters < 1000) return '${(meters / 10).round() * 10} m';
  final km = meters / 1000;
  return km < 10 ? '${km.toStringAsFixed(1)} km' : '${km.round()} km';
}

/// "3 min", "1 h 05 min".
String formatDuration(num seconds) {
  final minutes = (seconds / 60).round();
  if (minutes < 1) return 'Under 1 min';
  if (minutes < 60) return '$minutes min';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return m == 0 ? '$h h' : '$h h ${m.toString().padLeft(2, '0')} min';
}

/// The time of arrival for a trip that starts now.
String formatArrival(num seconds, {DateTime? now}) {
  final at = (now ?? DateTime.now()).add(Duration(seconds: seconds.round()));
  final h = at.hour % 12 == 0 ? 12 : at.hour % 12;
  final m = at.minute.toString().padLeft(2, '0');
  return '$h:$m ${at.hour < 12 ? 'AM' : 'PM'}';
}

/// The index of the point on [line] closest to [p]. Used to trim the part of a route already driven.
int nearestIndex(List<LatLng> line, LatLng p) {
  var best = 0;
  var bestMeters = double.infinity;
  for (var i = 0; i < line.length; i++) {
    final d = haversineMeters(line[i], p);
    if (d < bestMeters) {
      bestMeters = d;
      best = i;
    }
  }
  return best;
}

/// Metres from [p] to the closest point of [line]. Large means the traveller left the route.
double offRouteMeters(List<LatLng> line, LatLng p) {
  if (line.isEmpty) return 0;
  var best = double.infinity;
  for (final q in line) {
    final d = haversineMeters(q, p);
    if (d < best) best = d;
  }
  return best;
}

/// A bounding box that holds every point, or null when there are none.
LatLngBounds? boundsOf(Iterable<LatLng> points) {
  final list = points.toList();
  if (list.isEmpty) return null;
  return LatLngBounds.fromPoints(list);
}
