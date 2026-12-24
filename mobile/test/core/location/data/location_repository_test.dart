import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/location/data/data_sources/geolocator_location_data_source.dart';
import 'package:smart_dispatch_mobile/core/location/data/repositories/location_repository_impl.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_availability.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_fix.dart';

class MockLocationDataSource extends Mock
    implements GeolocatorLocationDataSource {}

Position _position({
  double latitude = 24.713552,
  double longitude = 46.675297,
  double accuracy = 12.5,
  double heading = 0,
  double speed = 0,
}) => Position(
  latitude: latitude,
  longitude: longitude,
  timestamp: DateTime.utc(2026),
  accuracy: accuracy,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: heading,
  headingAccuracy: 0,
  speed: speed,
  speedAccuracy: 0,
);

void main() {
  late MockLocationDataSource source;
  late LocationRepositoryImpl repository;

  setUp(() {
    source = MockLocationDataSource();
    repository = LocationRepositoryImpl(source);
  });

  group('checkAvailability', () {
    test('maps ready services and granted permissions', () async {
      when(() => source.isLocationServiceEnabled())
          .thenAnswer((_) async => true);
      for (final granted in [
        LocationPermission.whileInUse,
        LocationPermission.always,
      ]) {
        when(() => source.checkPermission()).thenAnswer((_) async => granted);

        expect(
          await repository.checkAvailability(),
          const LocationAvailability(
            serviceEnabled: true,
            permission: LocationPermissionState.granted,
          ),
        );
      }
    });

    test(
      'maps denied, permanently denied and undetermined permissions',
      () async {
        when(() => source.isLocationServiceEnabled())
            .thenAnswer((_) async => true);
        final cases = {
          LocationPermission.denied: LocationPermissionState.denied,
          LocationPermission.deniedForever:
              LocationPermissionState.deniedForever,
          LocationPermission.unableToDetermine: LocationPermissionState.denied,
        };
        for (final entry in cases.entries) {
          when(() => source.checkPermission())
              .thenAnswer((_) async => entry.key);

          expect(
            await repository.checkAvailability(),
            LocationAvailability(serviceEnabled: true, permission: entry.value),
          );
        }
      },
    );

    test('reports disabled services with the current permission', () async {
      when(() => source.isLocationServiceEnabled())
          .thenAnswer((_) async => false);
      when(() => source.checkPermission())
          .thenAnswer((_) async => LocationPermission.whileInUse);

      expect(
        await repository.checkAvailability(),
        const LocationAvailability(
          serviceEnabled: false,
          permission: LocationPermissionState.granted,
        ),
      );
    });

    test('wraps unexpected errors', () async {
      when(() => source.isLocationServiceEnabled())
          .thenThrow(StateError('platform failure'));

      await expectLater(
        repository.checkAvailability(),
        throwsA(isA<UnexpectedFailure>()),
      );
    });
  });

  group('requestPermission', () {
    test('maps every platform permission state', () async {
      final cases = {
        LocationPermission.whileInUse: LocationPermissionState.granted,
        LocationPermission.always: LocationPermissionState.granted,
        LocationPermission.denied: LocationPermissionState.denied,
        LocationPermission.deniedForever: LocationPermissionState.deniedForever,
        LocationPermission.unableToDetermine: LocationPermissionState.denied,
      };
      for (final entry in cases.entries) {
        when(() => source.requestPermission())
            .thenAnswer((_) async => entry.key);

        expect(await repository.requestPermission(), entry.value);
      }
    });

    test('wraps unexpected errors', () async {
      when(() => source.requestPermission())
          .thenThrow(StateError('platform failure'));

      await expectLater(
        repository.requestPermission(),
        throwsA(isA<UnexpectedFailure>()),
      );
    });
  });

  group('getCurrentLocation', () {
    void stubGranted() {
      when(() => source.isLocationServiceEnabled())
          .thenAnswer((_) async => true);
      when(() => source.checkPermission())
          .thenAnswer((_) async => LocationPermission.whileInUse);
    }

    test('returns the fix point and accuracy', () async {
      stubGranted();
      when(() => source.getBestFix()).thenAnswer((_) async => _position());

      expect(
        await repository.getCurrentLocation(),
        LocationFix(
          point: GeoPoint(latitude: 24.713552, longitude: 46.675297),
          accuracyInMeters: 12.5,
        ),
      );
    });

    test('fails when location services are disabled', () async {
      when(() => source.isLocationServiceEnabled())
          .thenAnswer((_) async => false);

      await expectLater(
        repository.getCurrentLocation(),
        throwsA(isA<LocationServiceDisabledFailure>()),
      );
      verifyNever(() => source.getBestFix());
    });

    test('fails without fetching when permission is denied', () async {
      when(() => source.isLocationServiceEnabled())
          .thenAnswer((_) async => true);
      when(() => source.checkPermission())
          .thenAnswer((_) async => LocationPermission.denied);

      await expectLater(
        repository.getCurrentLocation(),
        throwsA(
          isA<LocationPermissionDeniedFailure>().having(
            (failure) => failure.permanently,
            'permanently',
            isFalse,
          ),
        ),
      );
      verifyNever(() => source.getBestFix());
    });

    test('marks permission denied forever as permanent', () async {
      when(() => source.isLocationServiceEnabled())
          .thenAnswer((_) async => true);
      when(() => source.checkPermission())
          .thenAnswer((_) async => LocationPermission.deniedForever);

      await expectLater(
        repository.getCurrentLocation(),
        throwsA(
          isA<LocationPermissionDeniedFailure>().having(
            (failure) => failure.permanently,
            'permanently',
            isTrue,
          ),
        ),
      );
      verifyNever(() => source.getBestFix());
    });

    test('maps a disabled service exception from the fix stream', () async {
      stubGranted();
      when(() => source.getBestFix())
          .thenThrow(const LocationServiceDisabledException());

      await expectLater(
        repository.getCurrentLocation(),
        throwsA(isA<LocationServiceDisabledFailure>()),
      );
    });

    test('maps a permission denied exception thrown mid-fetch', () async {
      var checks = 0;
      when(() => source.isLocationServiceEnabled())
          .thenAnswer((_) async => true);
      when(() => source.checkPermission()).thenAnswer((_) async {
        checks++;
        return checks == 1
            ? LocationPermission.whileInUse
            : LocationPermission.deniedForever;
      });
      when(() => source.getBestFix())
          .thenThrow(const PermissionDeniedException(null));

      await expectLater(
        repository.getCurrentLocation(),
        throwsA(
          isA<LocationPermissionDeniedFailure>().having(
            (failure) => failure.permanently,
            'permanently',
            isTrue,
          ),
        ),
      );
    });

    test(
      'reports non-permanent denial when the recheck cannot confirm it',
      () async {
        when(() => source.isLocationServiceEnabled())
            .thenAnswer((_) async => true);
        when(() => source.checkPermission())
            .thenAnswer((_) async => LocationPermission.whileInUse);
        when(() => source.getBestFix())
            .thenThrow(const PermissionDeniedException('revoked'));

        await expectLater(
          repository.getCurrentLocation(),
          throwsA(
            isA<LocationPermissionDeniedFailure>().having(
              (failure) => failure.permanently,
              'permanently',
              isFalse,
            ),
          ),
        );
      },
    );

    test('maps a fix timeout', () async {
      stubGranted();
      when(() => source.getBestFix())
          .thenAnswer((_) async => throw TimeoutException('no fix'));

      await expectLater(
        repository.getCurrentLocation(),
        throwsA(isA<LocationTimeoutFailure>()),
      );
    });

    test('wraps unexpected fix errors', () async {
      stubGranted();
      when(() => source.getBestFix())
          .thenAnswer((_) async => throw StateError('driver failure'));

      await expectLater(
        repository.getCurrentLocation(),
        throwsA(isA<UnexpectedFailure>()),
      );
    });

    test('wraps out-of-range coordinates as an unexpected failure', () async {
      stubGranted();
      when(() => source.getBestFix())
          .thenAnswer((_) async => _position(latitude: 91));

      await expectLater(
        repository.getCurrentLocation(),
        throwsA(isA<UnexpectedFailure>()),
      );
    });

    test('wraps an invalid accuracy as an unexpected failure', () async {
      stubGranted();
      when(() => source.getBestFix())
          .thenAnswer((_) async => _position(accuracy: -1));

      await expectLater(
        repository.getCurrentLocation(),
        throwsA(isA<UnexpectedFailure>()),
      );
    });
  });

  group('watchPosition', () {
    test('streams fixes mapped to domain values', () async {
      when(() => source.watchPosition()).thenAnswer(
        (_) => Stream.fromIterable([_position(), _position(latitude: 24.8)]),
      );

      final fixes = await repository.watchPosition().toList();

      expect(fixes, [
        LocationFix(
          point: GeoPoint(latitude: 24.713552, longitude: 46.675297),
          accuracyInMeters: 12.5,
        ),
        LocationFix(
          point: GeoPoint(latitude: 24.8, longitude: 46.675297),
          accuracyInMeters: 12.5,
        ),
      ]);
    });

    test('maps a disabled service error from the stream', () async {
      when(() => source.watchPosition()).thenAnswer(
        (_) => Stream<Position>.error(const LocationServiceDisabledException()),
      );

      await expectLater(
        repository.watchPosition().toList(),
        throwsA(isA<LocationServiceDisabledFailure>()),
      );
    });

    test('maps a permission denied error, rechecking permanence', () async {
      when(() => source.checkPermission())
          .thenAnswer((_) async => LocationPermission.deniedForever);
      when(() => source.watchPosition()).thenAnswer(
        (_) => Stream<Position>.error(const PermissionDeniedException(null)),
      );

      await expectLater(
        repository.watchPosition().toList(),
        throwsA(
          isA<LocationPermissionDeniedFailure>().having(
            (failure) => failure.permanently,
            'permanently',
            isTrue,
          ),
        ),
      );
    });

    test(
      'shares one source stream between listeners until the last cancels',
      () async {
        final sourceController = StreamController<Position>();
        addTearDown(sourceController.close);
        var sourceCalls = 0;
        when(() => source.watchPosition()).thenAnswer((_) {
          sourceCalls++;
          return sourceController.stream;
        });

        final first = <LocationFix>[];
        final second = <LocationFix>[];
        final firstSub = repository.watchPosition().listen(first.add);
        final secondSub = repository.watchPosition().listen(second.add);
        await pumpEventQueue();

        sourceController.add(_position());
        await pumpEventQueue();
        expect(first, hasLength(1));
        expect(second, hasLength(1));
        expect(sourceCalls, 1);

        await firstSub.cancel();
        await pumpEventQueue();
        sourceController.add(_position(latitude: 24.8));
        await pumpEventQueue();

        expect(first, hasLength(1));
        expect(second, hasLength(2));
        expect(sourceCalls, 1);

        await secondSub.cancel();
        await pumpEventQueue();
      },
    );

    test('carries the device heading while moving', () async {
      when(() => source.watchPosition()).thenAnswer(
        (_) => Stream<Position>.value(_position(heading: 90, speed: 3)),
      );

      final fixes = await repository.watchPosition().toList();

      expect(fixes.single.headingDegrees, 90);
    });

    test('drops the heading while stationary or invalid', () async {
      when(() => source.watchPosition()).thenAnswer(
        (_) => Stream.fromIterable([
          _position(heading: 90, speed: 0),
          _position(heading: -1, speed: 3),
        ]),
      );

      final fixes = await repository.watchPosition().toList();

      expect(fixes.map((fix) => fix.headingDegrees), [null, null]);
    });

    test(
      'maps a synchronous stream creation failure to a stream error',
      () async {
        when(() => source.watchPosition())
            .thenThrow(StateError('no platform stream'));

        await expectLater(
          repository.watchPosition().toList(),
          throwsA(isA<UnexpectedFailure>()),
        );
      },
    );

    test(
      'recovers a long-lived listener after a synchronous creation failure',
      () async {
        final sourceController = StreamController<Position>();
        addTearDown(sourceController.close);
        var sourceCalls = 0;
        when(() => source.watchPosition()).thenAnswer((_) {
          sourceCalls++;
          if (sourceCalls == 1) throw StateError('not ready yet');
          return sourceController.stream;
        });

        final retrying = LocationRepositoryImpl(
          source,
          streamRetryDelay: Duration.zero,
        );
        final fixes = <LocationFix>[];
        final errors = <Object>[];
        final subscription = retrying.watchPosition().listen(
          fixes.add,
          onError: errors.add,
          cancelOnError: false,
        );
        addTearDown(subscription.cancel);

        // The original listener stays attached (cancelOnError: false)
        // and must still receive fixes once creation succeeds.
        for (var i = 0; i < 50 && sourceCalls < 2; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
        sourceController.add(_position());
        await pumpEventQueue();

        expect(errors.whereType<UnexpectedFailure>(), hasLength(1));
        expect(fixes, hasLength(1));
      },
    );

    test(
      'does not retry after the last listener cancels following a sync failure',
      () async {
        final sourceController = StreamController<Position>();
        addTearDown(sourceController.close);
        var sourceCalls = 0;
        when(() => source.watchPosition()).thenAnswer((_) {
          sourceCalls++;
          if (sourceCalls == 1) throw StateError('not ready yet');
          return sourceController.stream;
        });

        final retrying = LocationRepositoryImpl(
          source,
          streamRetryDelay: const Duration(milliseconds: 200),
        );
        final errors = <Object>[];
        final subscription = retrying.watchPosition().listen(
          (_) {},
          onError: errors.add,
          cancelOnError: false,
        );
        for (var i = 0; i < 50 && errors.isEmpty; i++) {
          await pumpEventQueue();
        }
        expect(errors.whereType<UnexpectedFailure>(), hasLength(1));

        await subscription.cancel();
        // Past the retry delay: no retry without listeners, and the
        // dead controller is forgotten.
        await Future<void>.delayed(const Duration(milliseconds: 250));
        await pumpEventQueue();
        expect(sourceCalls, 1);

        // A fresh subscription starts a new platform stream.
        final fixes = <LocationFix>[];
        final second = retrying.watchPosition().listen(
          fixes.add,
          onError: errors.add,
          cancelOnError: false,
        );
        addTearDown(second.cancel);
        await pumpEventQueue();
        sourceController.add(_position());
        await pumpEventQueue();

        expect(sourceCalls, 2);
        expect(fixes, hasLength(1));
      },
    );

    test(
      'does not retry after a synchronous blocked failure and recovers fresh',
      () async {
        final sourceController = StreamController<Position>();
        addTearDown(sourceController.close);
        var sourceCalls = 0;
        when(() => source.checkPermission())
            .thenAnswer((_) async => LocationPermission.whileInUse);
        when(() => source.watchPosition()).thenAnswer((_) {
          sourceCalls++;
          if (sourceCalls == 1) {
            throw const PermissionDeniedException(null);
          }
          return sourceController.stream;
        });

        final retrying = LocationRepositoryImpl(
          source,
          streamRetryDelay: const Duration(milliseconds: 20),
        );
        final errors = <Object>[];
        var done = false;
        final subscription = retrying.watchPosition().listen(
          (_) {},
          onError: errors.add,
          onDone: () => done = true,
          cancelOnError: false,
        );
        for (var i = 0; i < 50 && errors.isEmpty; i++) {
          await pumpEventQueue();
        }
        expect(
          errors.whereType<LocationPermissionDeniedFailure>(),
          hasLength(1),
        );

        // Past the retry delay: blocked failures must not retry, and
        // the stream shuts down cleanly (done) instead of hanging.
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await pumpEventQueue();
        expect(sourceCalls, 1);
        expect(done, isTrue);
        await subscription.cancel();

        // A fresh subscription after the clean shutdown starts a new
        // platform stream (e.g. after permission is granted).
        final fixes = <LocationFix>[];
        final second = retrying.watchPosition().listen(
          fixes.add,
          onError: errors.add,
          cancelOnError: false,
        );
        addTearDown(second.cancel);
        await pumpEventQueue();
        sourceController.add(_position());
        await pumpEventQueue();

        expect(sourceCalls, 2);
        expect(fixes, hasLength(1));
      },
    );

    test('wraps out-of-range streamed coordinates', () async {
      when(() => source.watchPosition())
          .thenAnswer((_) => Stream<Position>.value(_position(latitude: 91)));

      await expectLater(
        repository.watchPosition().toList(),
        throwsA(isA<UnexpectedFailure>()),
      );
    });
  });

  group('settings', () {
    test('opens app and location settings through the source', () async {
      when(() => source.openAppSettings()).thenAnswer((_) async => true);
      when(() => source.openLocationSettings()).thenAnswer((_) async => false);

      expect(await repository.openAppSettings(), isTrue);
      expect(await repository.openLocationSettings(), isFalse);
    });

    test('wraps settings failures', () async {
      when(() => source.openAppSettings()).thenThrow(StateError('denied'));
      when(() => source.openLocationSettings()).thenThrow(StateError('denied'));

      await expectLater(
        repository.openAppSettings(),
        throwsA(isA<UnexpectedFailure>()),
      );
      await expectLater(
        repository.openLocationSettings(),
        throwsA(isA<UnexpectedFailure>()),
      );
    });
  });
}
