import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:smart_dispatch_mobile/core/location/data/data_sources/geolocator_location_data_source.dart';

class _FakeGeolocatorPlatform extends GeolocatorPlatform {
  bool serviceEnabled = true;
  LocationPermission permission = LocationPermission.whileInUse;
  LocationPermission permissionToRequest = LocationPermission.whileInUse;
  bool appSettingsOpened = true;
  bool locationSettingsOpened = true;
  LocationSettings? lastSettings;

  final StreamController<Position> controller = StreamController<Position>();
  bool streamCancelled = false;
  int streamCalls = 0;
  Object? streamCreationError;

  @override
  Future<bool> isLocationServiceEnabled() async => serviceEnabled;

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async => permissionToRequest;

  @override
  Future<bool> openAppSettings() async => appSettingsOpened;

  @override
  Future<bool> openLocationSettings() async => locationSettingsOpened;

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) {
    streamCalls++;
    lastSettings = locationSettings;
    final error = streamCreationError;
    if (error != null) throw error;
    controller.onCancel = () => streamCancelled = true;
    return controller.stream;
  }
}

Position _position({
  double latitude = 24.7,
  double longitude = 46.6,
  double accuracy = 10,
}) => Position(
  latitude: latitude,
  longitude: longitude,
  timestamp: DateTime.utc(2026),
  accuracy: accuracy,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

void main() {
  late GeolocatorPlatform original;
  late _FakeGeolocatorPlatform platform;

  setUpAll(() {
    original = GeolocatorPlatform.instance;
  });

  setUp(() {
    platform = _FakeGeolocatorPlatform();
    GeolocatorPlatform.instance = platform;
  });

  tearDown(() {
    GeolocatorPlatform.instance = original;
    if (!platform.controller.isClosed) {
      unawaited(platform.controller.close());
    }
  });

  test('delegates service, permission and settings calls', () async {
    const source = GeolocatorLocationDataSource();

    expect(await source.isLocationServiceEnabled(), isTrue);
    platform.serviceEnabled = false;
    expect(await source.isLocationServiceEnabled(), isFalse);

    expect(await source.checkPermission(), LocationPermission.whileInUse);
    platform.permissionToRequest = LocationPermission.deniedForever;
    expect(await source.requestPermission(), LocationPermission.deniedForever);

    expect(await source.openAppSettings(), isTrue);
    platform.appSettingsOpened = false;
    expect(await source.openAppSettings(), isFalse);

    expect(await source.openLocationSettings(), isTrue);
    platform.locationSettingsOpened = false;
    expect(await source.openLocationSettings(), isFalse);
  });

  test('requests high accuracy updates without a distance filter', () async {
    final source = GeolocatorLocationDataSource(
      fixWindow: const Duration(milliseconds: 15),
    );

    await expectLater(source.getBestFix(), throwsA(isA<TimeoutException>()));

    expect(platform.streamCalls, 1);
    expect(platform.lastSettings?.accuracy, LocationAccuracy.high);
    expect(platform.lastSettings?.distanceFilter, 0);
  });

  test('returns the most accurate fix seen when the window closes', () async {
    final source = GeolocatorLocationDataSource(
      fixWindow: const Duration(milliseconds: 60),
      targetAccuracyInMeters: 5,
    );
    final future = source.getBestFix();

    platform.controller
      ..add(_position(accuracy: 80, latitude: 1))
      ..add(_position(accuracy: 35, latitude: 2))
      ..add(_position(accuracy: 50, latitude: 3));

    final fix = await future;

    expect(fix.latitude, 2);
    expect(fix.accuracy, 35);
    expect(platform.streamCancelled, isTrue);
  });

  test('finishes early once a fix reaches the target accuracy', () async {
    final source = GeolocatorLocationDataSource(
      fixWindow: const Duration(seconds: 30),
      targetAccuracyInMeters: 20,
    );
    final future = source.getBestFix();

    platform.controller
      ..add(_position(accuracy: 60, latitude: 1))
      ..add(_position(accuracy: 20, latitude: 2));

    final fix = await future.timeout(const Duration(seconds: 2));

    expect(fix.latitude, 2);
    expect(fix.accuracy, 20);
    expect(platform.streamCancelled, isTrue);
  });

  test(
    'fails with a TimeoutException and cancels when no fix arrives',
    () async {
      final source = GeolocatorLocationDataSource(
        fixWindow: const Duration(milliseconds: 20),
      );

      await expectLater(source.getBestFix(), throwsA(isA<TimeoutException>()));
      expect(platform.streamCancelled, isTrue);
    },
  );

  test('ignores fixes emitted after completion', () async {
    final source = GeolocatorLocationDataSource(
      fixWindow: const Duration(seconds: 30),
      targetAccuracyInMeters: 20,
    );
    final future = source.getBestFix();

    platform.controller.add(_position(accuracy: 10, latitude: 1));
    final fix = await future.timeout(const Duration(seconds: 2));
    platform.controller.add(_position(accuracy: 5, latitude: 2));
    await pumpEventQueue();

    expect(fix.latitude, 1);
    expect(platform.streamCancelled, isTrue);
  });

  test('forwards stream errors', () async {
    final source = GeolocatorLocationDataSource(
      fixWindow: const Duration(seconds: 30),
    );
    final future = source.getBestFix();

    platform.controller.addError(const LocationServiceDisabledException());

    await expectLater(future, throwsA(isA<LocationServiceDisabledException>()));
    expect(platform.streamCancelled, isTrue);
  });

  test('propagates stream creation errors', () async {
    platform.streamCreationError = StateError('no stream');
    const source = GeolocatorLocationDataSource();

    await expectLater(source.getBestFix(), throwsA(isA<StateError>()));
  });
}
