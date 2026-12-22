import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/location/data/data_sources/geolocator_location_data_source.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_availability.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_fix.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_repository.dart';

final class LocationRepositoryImpl implements LocationRepository {
  const LocationRepositoryImpl(this._source);

  final GeolocatorLocationDataSource _source;

  @override
  Future<LocationAvailability> checkAvailability() async {
    try {
      final serviceEnabled = await _source.isLocationServiceEnabled();
      final permission = _mapPermission(await _source.checkPermission());
      return LocationAvailability(
        serviceEnabled: serviceEnabled,
        permission: permission,
      );
    } on Failure {
      rethrow;
    } catch (error, stackTrace) {
      Error.throwWithStackTrace(
        UnexpectedFailure(cause: error, stackTrace: stackTrace),
        stackTrace,
      );
    }
  }

  @override
  Future<LocationPermissionState> requestPermission() async {
    try {
      return _mapPermission(await _source.requestPermission());
    } on Failure {
      rethrow;
    } catch (error, stackTrace) {
      Error.throwWithStackTrace(
        UnexpectedFailure(cause: error, stackTrace: stackTrace),
        stackTrace,
      );
    }
  }

  @override
  Future<LocationFix> getCurrentLocation() async {
    try {
      final serviceEnabled = await _source.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw const LocationServiceDisabledFailure();
      }

      switch (_mapPermission(await _source.checkPermission())) {
        case LocationPermissionState.granted:
          break;
        case LocationPermissionState.denied:
          throw const LocationPermissionDeniedFailure();
        case LocationPermissionState.deniedForever:
          throw const LocationPermissionDeniedFailure(permanently: true);
      }

      final position = await _source.getBestFix();
      try {
        return LocationFix(
          point: GeoPoint(
            latitude: position.latitude,
            longitude: position.longitude,
          ),
          accuracyInMeters: position.accuracy,
        );
      } on FormatException catch (error, stackTrace) {
        Error.throwWithStackTrace(
          UnexpectedFailure(cause: error, stackTrace: stackTrace),
          stackTrace,
        );
      }
    } on Failure {
      rethrow;
    } on LocationServiceDisabledException catch (error, stackTrace) {
      Error.throwWithStackTrace(
        LocationServiceDisabledFailure(cause: error, stackTrace: stackTrace),
        stackTrace,
      );
    } on PermissionDeniedException catch (error, stackTrace) {
      final permanent = await _isPermanentlyDenied();
      Error.throwWithStackTrace(
        LocationPermissionDeniedFailure(
          permanently: permanent,
          cause: error,
          stackTrace: stackTrace,
        ),
        stackTrace,
      );
    } on TimeoutException catch (error, stackTrace) {
      Error.throwWithStackTrace(
        LocationTimeoutFailure(cause: error, stackTrace: stackTrace),
        stackTrace,
      );
    } catch (error, stackTrace) {
      Error.throwWithStackTrace(
        UnexpectedFailure(cause: error, stackTrace: stackTrace),
        stackTrace,
      );
    }
  }

  @override
  Stream<LocationFix> watchPosition() async* {
    try {
      await for (final position in _source.watchPosition()) {
        try {
          yield LocationFix(
            point: GeoPoint(
              latitude: position.latitude,
              longitude: position.longitude,
            ),
            accuracyInMeters: position.accuracy,
          );
        } on FormatException catch (error, stackTrace) {
          Error.throwWithStackTrace(
            UnexpectedFailure(cause: error, stackTrace: stackTrace),
            stackTrace,
          );
        }
      }
    } on Failure {
      rethrow;
    } on LocationServiceDisabledException catch (error, stackTrace) {
      Error.throwWithStackTrace(
        LocationServiceDisabledFailure(cause: error, stackTrace: stackTrace),
        stackTrace,
      );
    } on PermissionDeniedException catch (error, stackTrace) {
      final permanent = await _isPermanentlyDenied();
      Error.throwWithStackTrace(
        LocationPermissionDeniedFailure(
          permanently: permanent,
          cause: error,
          stackTrace: stackTrace,
        ),
        stackTrace,
      );
    } catch (error, stackTrace) {
      Error.throwWithStackTrace(
        UnexpectedFailure(cause: error, stackTrace: stackTrace),
        stackTrace,
      );
    }
  }

  @override
  Future<bool> openAppSettings() async {
    try {
      return await _source.openAppSettings();
    } catch (error, stackTrace) {
      Error.throwWithStackTrace(
        UnexpectedFailure(cause: error, stackTrace: stackTrace),
        stackTrace,
      );
    }
  }

  @override
  Future<bool> openLocationSettings() async {
    try {
      return await _source.openLocationSettings();
    } catch (error, stackTrace) {
      Error.throwWithStackTrace(
        UnexpectedFailure(cause: error, stackTrace: stackTrace),
        stackTrace,
      );
    }
  }

  Future<bool> _isPermanentlyDenied() async {
    try {
      return _mapPermission(await _source.checkPermission()) ==
          LocationPermissionState.deniedForever;
    } catch (_) {
      return false;
    }
  }
}

LocationPermissionState _mapPermission(LocationPermission permission) =>
    switch (permission) {
      LocationPermission.whileInUse ||
      LocationPermission.always => LocationPermissionState.granted,
      LocationPermission.denied => LocationPermissionState.denied,
      LocationPermission.deniedForever => LocationPermissionState.deniedForever,
      LocationPermission.unableToDetermine => LocationPermissionState.denied,
    };
