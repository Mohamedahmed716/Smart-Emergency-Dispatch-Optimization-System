import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/location/data/data_sources/geolocator_location_data_source.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_availability.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_fix.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_repository.dart';

final class LocationRepositoryImpl implements LocationRepository {
  LocationRepositoryImpl(
    this._source, {
    this.streamRetryDelay = const Duration(seconds: 1),
  });

  final GeolocatorLocationDataSource _source;

  /// Delay before retrying after a synchronous stream-creation
  /// failure. Injectable for tests.
  final Duration streamRetryDelay;

  /// The one shared stream every [watchPosition] caller listens to.
  ///
  /// Geolocator's platform streams are single-subscription at the native
  /// layer, so each consumer must not open its own. This broadcast
  /// controller starts the platform stream on the first listener and
  /// stops it when the last listener cancels, on every platform.
  StreamController<LocationFix>? _controller;
  StreamSubscription<Position>? _subscription;
  Timer? _retryTimer;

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
        return _toFix(position);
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
  Stream<LocationFix> watchPosition() {
    late final StreamController<LocationFix> controller;
    controller = _controller ??= StreamController<LocationFix>.broadcast(
      onListen: () => _start(controller),
      onCancel: () => _stop(controller),
    );
    return controller.stream;
  }

  void _start(StreamController<LocationFix> controller) {
    if (_subscription != null) return;
    try {
      _subscription = _source.watchPosition().listen(
        (position) {
          if (controller.isClosed) return;
          try {
            controller.add(_toFix(position));
          } on FormatException catch (error, stackTrace) {
            controller.addError(
              UnexpectedFailure(cause: error, stackTrace: stackTrace),
              stackTrace,
            );
          }
        },
        onError: (Object error, StackTrace stackTrace) =>
            unawaited(_deliverError(controller, error, stackTrace)),
        onDone: () {
          _retryTimer?.cancel();
          _retryTimer = null;
          _subscription = null;
          if (identical(_controller, controller)) _controller = null;
          if (!controller.isClosed) unawaited(controller.close());
        },
        cancelOnError: false,
      );
    } catch (error, stackTrace) {
      // Creating or listening to the platform stream can fail
      // synchronously (before any stream error exists). Deliver it
      // through the same mapped stream-error path instead of letting
      // it escape onListen as an unhandled error, which would leave
      // listeners hanging forever — then schedule a retry: long-lived
      // listeners (cancelOnError: false) stay attached to this
      // controller and would otherwise never trigger a new start.
      unawaited(_deliverError(controller, error, stackTrace));
      // Blocked failures (GPS off / permission denied) never retry:
      // _deliverError closes the controller for those, and starting
      // again only happens on a fresh watchPosition() call once the
      // user has re-enabled access. Transient failures retry so
      // long-lived listeners recover without resubscribing.
      if (!_isBlockingError(error)) _scheduleRetry(controller);
    }
  }

  /// GPS-off / permission-denied errors, in either their platform or
  /// mapped [Failure] form. Tracking must stop for these, not retry.
  static bool _isBlockingError(Object error) =>
      error is PermissionDeniedException ||
      error is LocationServiceDisabledException ||
      error is LocationPermissionDeniedFailure ||
      error is LocationServiceDisabledFailure;

  void _scheduleRetry(StreamController<LocationFix> controller) {
    if (_retryTimer?.isActive ?? false) return;
    _retryTimer = Timer(streamRetryDelay, () {
      _retryTimer = null;
      if (controller.isClosed || !identical(_controller, controller)) return;
      if (!controller.hasListener) {
        // Nobody is listening anymore: forget this controller so the
        // next watchPosition() call starts cleanly instead of reusing
        // a dead stream.
        _controller = null;
        return;
      }
      _start(controller);
    });
  }

  Future<void> _deliverError(
    StreamController<LocationFix> controller,
    Object error,
    StackTrace stackTrace,
  ) async {
    if (controller.isClosed) return;
    final failure = await _streamFailure(error, stackTrace);
    if (controller.isClosed) return;
    controller.addError(failure, stackTrace);
    if (_isBlockingError(error) || _isBlockingError(failure)) {
      await _closeBlocked(controller);
    }
  }

  /// Clean shutdown after a blocked failure: cancel the source
  /// subscription, forget this controller, and close it so listeners
  /// receive done instead of staying attached to a dead stream. The
  /// next watchPosition() call starts a fresh platform stream.
  Future<void> _closeBlocked(StreamController<LocationFix> controller) async {
    _retryTimer?.cancel();
    _retryTimer = null;
    final subscription = _subscription;
    _subscription = null;
    if (subscription != null) await subscription.cancel();
    if (identical(_controller, controller)) _controller = null;
    if (!controller.isClosed) await controller.close();
  }

  void _stop(StreamController<LocationFix> controller) {
    _retryTimer?.cancel();
    _retryTimer = null;
    final subscription = _subscription;
    _subscription = null;
    if (subscription != null) unawaited(subscription.cancel());
    if (identical(_controller, controller)) _controller = null;
  }

  static LocationFix _toFix(Position position) => LocationFix(
    point: GeoPoint(latitude: position.latitude, longitude: position.longitude),
    accuracyInMeters: position.accuracy,
    headingDegrees: _headingDegrees(position),
  );

  /// The platform heading, only when it is trustworthy: platforms
  /// report a bogus heading (0 on Android, -1 on iOS) while stationary
  /// or without a speed, so require a real speed before trusting it.
  static double? _headingDegrees(Position position) {
    final heading = position.heading;
    final speed = position.speed;
    if (!heading.isFinite || heading < 0 || heading >= 360) return null;
    if (!speed.isFinite || speed < 0.5) return null;
    return heading;
  }

  Future<Failure> _streamFailure(Object error, StackTrace stackTrace) async {
    if (error is Failure) return error;
    if (error is LocationServiceDisabledException) {
      return LocationServiceDisabledFailure(
        cause: error,
        stackTrace: stackTrace,
      );
    }
    if (error is PermissionDeniedException) {
      final permanent = await _isPermanentlyDenied();
      return LocationPermissionDeniedFailure(
        permanently: permanent,
        cause: error,
        stackTrace: stackTrace,
      );
    }
    return UnexpectedFailure(cause: error, stackTrace: stackTrace);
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
