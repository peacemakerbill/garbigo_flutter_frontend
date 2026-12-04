import 'dart:async';

import 'package:garbigo_frontend/features/maps/garbigo_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class LocationUnavailable implements Exception {
  const LocationUnavailable(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Asks for permission when needed. Throws [LocationUnavailable] with a message fit to show the user.
Future<void> ensureLocationAccess() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw const LocationUnavailable('Turn on location services to use your position.');
  }
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission == LocationPermission.denied) {
    throw const LocationUnavailable('Location permission was not granted.');
  }
  if (permission == LocationPermission.deniedForever) {
    throw const LocationUnavailable('Location permission is blocked. Allow it in the system settings.');
  }
}

DevicePosition _of(Position p) => DevicePosition(
      LatLng(p.latitude, p.longitude),
      accuracy: p.accuracy,
      heading: p.heading >= 0 ? p.heading : null,
    );

Future<DevicePosition> currentPosition() async {
  await ensureLocationAccess();
  final p = await Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)),
  );
  return _of(p);
}

/// A steady stream of positions for navigation. A new fix arrives after the phone moves 8 metres.
Stream<DevicePosition> positionStream() async* {
  await ensureLocationAccess();
  yield* Geolocator.getPositionStream(
    locationSettings: const LocationSettings(accuracy: LocationAccuracy.bestForNavigation, distanceFilter: 8),
  ).map(_of);
}
