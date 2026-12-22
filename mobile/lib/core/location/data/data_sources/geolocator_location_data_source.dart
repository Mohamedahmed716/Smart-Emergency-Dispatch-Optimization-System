import 'dart:async';

import 'package:geolocator/geolocator.dart';

/// Thin wrapper over geolocator; returns SDK values for the repository to map.
class GeolocatorLocationDataSource {
  const GeolocatorLocationDataSource({
    this.fixWindow = const Duration(seconds: 8),
    this.targetAccuracyInMeters = 20,
  });

  /// How long to collect fixes before returning the best one seen.
  final Duration fixWindow;

  /// Accuracy at which a fix is good enough to return immediately.
  final double targetAccuracyInMeters;

  Future<bool> isLocationServiceEnabled() =>
      Geolocator.isLocationServiceEnabled();

  Future<LocationPermission> checkPermission() => Geolocator.checkPermission();

  Future<LocationPermission> requestPermission() =>
      Geolocator.requestPermission();

  /// Raw position stream at high accuracy with no distance filtering.
  Stream<Position> watchPosition() => Geolocator.getPositionStream(
    locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 0,
    ),
  );

  Future<bool> openAppSettings() => Geolocator.openAppSettings();

  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();

  /// Watches fixes for [fixWindow] and returns the most accurate one.
  ///
  /// Finishes early once a fix reaches [targetAccuracyInMeters], and throws a
  /// [TimeoutException] when no fix arrives before the window closes.
  Future<Position> getBestFix() {
    final completer = Completer<Position>();
    Position? best;
    StreamSubscription<Position>? subscription;
    Timer? timer;

    void stop() {
      timer?.cancel();
      timer = null;
      final active = subscription;
      subscription = null;
      if (active != null) unawaited(active.cancel());
    }

    void succeed(Position fix) {
      if (completer.isCompleted) return;
      stop();
      completer.complete(fix);
    }

    void fail(Object error, [StackTrace? stackTrace]) {
      if (completer.isCompleted) return;
      stop();
      completer.completeError(error, stackTrace);
    }

    try {
      timer = Timer(fixWindow, () {
        final fix = best;
        if (fix == null) {
          fail(TimeoutException('No location fix within $fixWindow'));
        } else {
          succeed(fix);
        }
      });
      subscription =
          Geolocator.getPositionStream(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 0,
            ),
          ).listen(
            (position) {
              final currentBest = best;
              if (currentBest == null ||
                  position.accuracy < currentBest.accuracy) {
                best = position;
              }
              if (position.accuracy <= targetAccuracyInMeters) {
                succeed(position);
              }
            },
            onError: fail,
            cancelOnError: true,
          );
    } catch (error, stackTrace) {
      fail(error, stackTrace);
    }

    return completer.future;
  }
}
