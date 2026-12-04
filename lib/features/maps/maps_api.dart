import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/features/maps/geo_math.dart';
import 'package:garbigo_frontend/features/maps/map_models.dart';
import 'package:latlong2/latlong.dart';

/// Talks to /api/v1/maps on the collection service. The Google key never reaches the app, the server holds it.
class MapsApi {
  MapsApi(this._dio);

  final Dio _dio;

  Map<String, dynamic> _map(Response<dynamic> r) => Map<String, dynamic>.from(r.data as Map);

  Future<MapsStatusInfo> status() async => MapsStatusInfo.fromJson(_map(await _dio.get('/maps/status')));

  /// Address suggestions for what the user has typed so far. [session] ties the typing to one billed Google session.
  Future<List<PlaceHit>> suggest(String query, {LatLng? near, String? session, int limit = 6}) async {
    final r = await _dio.get('/maps/places/suggest', queryParameters: {
      'q': query,
      'limit': limit,
      if (near != null) 'lat': near.latitude,
      if (near != null) 'lng': near.longitude,
      if (session != null) 'session': session,
    });
    final list = (_map(r)['suggestions'] as List? ?? const []).whereType<Map>();
    return list.map((e) => PlaceHit.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  Future<PlaceInfo> details(String placeId, {String? session}) async {
    final r = await _dio.get('/maps/places/details', queryParameters: {
      'placeId': placeId,
      if (session != null) 'session': session,
    });
    return PlaceInfo.fromJson(_map(r));
  }

  /// The address at a point, or null when there is nothing there.
  Future<PlaceInfo?> reverse(LatLng point) async {
    try {
      final r = await _dio.get('/maps/geocode/reverse', queryParameters: {'lat': point.latitude, 'lng': point.longitude});
      return PlaceInfo.fromJson(_map(r));
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<RouteInfo> directions(LatLng from, LatLng to, {List<LatLng> via = const [], String mode = 'driving'}) async {
    final r = await _dio.post('/maps/directions', data: {
      'origin': {'lat': from.latitude, 'lng': from.longitude},
      'destination': {'lat': to.latitude, 'lng': to.longitude},
      'waypoints': [for (final v in via) {'lat': v.latitude, 'lng': v.longitude}],
      'mode': mode,
    });
    return RouteInfo.fromJson(_map(r), decodePolyline);
  }

  /// Directions from [from] to a pickup. The client, its collector and staff may ask.
  Future<RouteInfo> directionsToRequest(String requestId, LatLng from, {String mode = 'driving'}) async {
    final r = await _dio.get('/maps/collections/$requestId/directions', queryParameters: {
      'fromLat': from.latitude,
      'fromLng': from.longitude,
      'mode': mode,
    });
    return RouteInfo.fromJson(_map(r), decodePolyline);
  }

  /// How far the assigned collector is and when they arrive.
  Future<EtaInfo> eta(String requestId) async =>
      EtaInfo.fromJson(_map(await _dio.get('/maps/collections/$requestId/eta')), decodePolyline);

  /// The collector's open jobs in the best visiting order.
  Future<OptimizedRouteInfo> collectorRoute(LatLng from, {bool returnToStart = false, String mode = 'driving'}) async {
    final r = await _dio.get('/maps/collector/route', queryParameters: {
      'fromLat': from.latitude,
      'fromLng': from.longitude,
      'returnToStart': returnToStart,
      'mode': mode,
    });
    return OptimizedRouteInfo.fromJson(_map(r), decodePolyline);
  }
}

final mapsApiProvider = Provider<MapsApi>((ref) => MapsApi(ref.watch(collectionDioProvider)));

/// A random id to group the keystrokes of one search into a single Google billing session.
String newPlacesSession() {
  final rnd = math.Random.secure();
  return List.generate(24, (_) => rnd.nextInt(16).toRadixString(16)).join();
}
