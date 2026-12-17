/// GPS fixes for evidence and loss locations.
library;

import 'dart:async';

import 'package:geolocator/geolocator.dart';

/// A position fix, or the reason there is none.
class GpsFix {
  const GpsFix({
    this.latitude,
    this.longitude,
    this.accuracyM,
    this.altitudeM,
    this.timestamp,
    this.error,
    this.isLastKnown = false,
  });

  final double? latitude;
  final double? longitude;
  final double? accuracyM;
  final double? altitudeM;
  final DateTime? timestamp;
  final String? error;

  /// The fix came from the device cache instead of a fresh reading.
  final bool isLastKnown;

  bool get ok => latitude != null && longitude != null;
}

abstract class LocationService {
  Future<GpsFix> currentFix({Duration timeout});
}

class GeolocatorLocationService implements LocationService {
  const GeolocatorLocationService();

  @override
  Future<GpsFix> currentFix({
    Duration timeout = const Duration(seconds: 20),
  }) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const GpsFix(error: 'Location services are turned off.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return const GpsFix(error: 'Location permission was not granted.');
      }
      try {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: LocationSettings(
            accuracy: LocationAccuracy.best,
            timeLimit: timeout,
          ),
        );
        return _fromPosition(pos, lastKnown: false);
      } on TimeoutException {
        final last = await Geolocator.getLastKnownPosition();
        if (last != null) return _fromPosition(last, lastKnown: true);
        return const GpsFix(error: 'No GPS fix yet. Try again in the open.');
      }
    } catch (e) {
      return GpsFix(error: 'Location unavailable on this device ($e).');
    }
  }

  GpsFix _fromPosition(Position pos, {required bool lastKnown}) => GpsFix(
    latitude: pos.latitude,
    longitude: pos.longitude,
    accuracyM: pos.accuracy,
    altitudeM: pos.altitude,
    timestamp: pos.timestamp,
    isLastKnown: lastKnown,
  );
}
