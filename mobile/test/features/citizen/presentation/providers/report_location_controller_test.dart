import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/location/data/location_providers.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_availability.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_fix.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_repository.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/providers/report_location_controller.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/report_location_state.dart';

class MockLocationRepository extends Mock implements LocationRepository {}

final _fix = LocationFix(
  point: GeoPoint(latitude: 24.713552, longitude: 46.675297),
  accuracyInMeters: 15,
);

const _granted = LocationAvailability(
  serviceEnabled: true,
  permission: LocationPermissionState.granted,
);
const _denied = LocationAvailability(
  serviceEnabled: true,
  permission: LocationPermissionState.denied,
);
const _deniedForever = LocationAvailability(
  serviceEnabled: true,
  permission: LocationPermissionState.deniedForever,
);
const _serviceOff = LocationAvailability(
  serviceEnabled: false,
  permission: LocationPermissionState.granted,
);

void main() {
  late MockLocationRepository repository;
  late ProviderContainer container;

  setUp(() {
    repository = MockLocationRepository();
    container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [locationRepositoryProvider.overrideWithValue(repository)],
    );
  });

  void keepAlive() {
    final subscription = container.listen(
      reportLocationControllerProvider,
      (_, _) {},
    );
    addTearDown(subscription.close);
  }

  Future<AsyncValue<ReportLocationState>> settle() async {
    try {
      await container.read(reportLocationControllerProvider.future);
    } catch (_) {
      // The error is asserted through the provider state.
    }
    return container.read(reportLocationControllerProvider);
  }

  test('resolves a ready fix when granted and services are on', () async {
    when(() => repository.checkAvailability())
        .thenAnswer((_) async => _granted);
    when(() => repository.getCurrentLocation()).thenAnswer((_) async => _fix);
    keepAlive();

    final state = await settle();

    expect(
      state.value,
      isA<ReportLocationReady>().having((value) => value.fix, 'fix', _fix),
    );
    verify(() => repository.getCurrentLocation()).called(1);
    verifyNever(() => repository.requestPermission());
  });

  test('reports disabled services without requesting a fix', () async {
    when(() => repository.checkAvailability())
        .thenAnswer((_) async => _serviceOff);
    keepAlive();

    final state = await settle();

    expect(state.value, isA<ReportLocationServiceDisabled>());
    verifyNever(() => repository.getCurrentLocation());
  });

  test('reports denied and permanently denied permissions', () async {
    when(() => repository.checkAvailability()).thenAnswer((_) async => _denied);
    keepAlive();
    expect((await settle()).value, isA<ReportLocationPermissionDenied>());

    container.invalidate(reportLocationControllerProvider);
    when(() => repository.checkAvailability())
        .thenAnswer((_) async => _deniedForever);
    expect((await settle()).value, isA<ReportLocationPermanentlyDenied>());
    verifyNever(() => repository.getCurrentLocation());
  });

  test('turns a fix timeout into an async error', () async {
    when(() => repository.checkAvailability())
        .thenAnswer((_) async => _granted);
    when(() => repository.getCurrentLocation())
        .thenAnswer((_) async => throw const LocationTimeoutFailure());
    keepAlive();

    final state = await settle();

    expect(state.hasError, isTrue);
    expect(state.error, isA<LocationTimeoutFailure>());
  });

  test('turns an unexpected failure into an async error', () async {
    when(() => repository.checkAvailability())
        .thenThrow(const UnexpectedFailure());
    keepAlive();

    final state = await settle();

    expect(state.hasError, isTrue);
    expect(state.error, isA<UnexpectedFailure>());
  });

  test('maps location failures raised while locating', () async {
    when(() => repository.checkAvailability())
        .thenAnswer((_) async => _granted);
    when(() => repository.getCurrentLocation())
        .thenAnswer((_) async => throw const LocationServiceDisabledFailure());
    keepAlive();

    expect((await settle()).value, isA<ReportLocationServiceDisabled>());

    container.invalidate(reportLocationControllerProvider);
    when(() => repository.getCurrentLocation())
        .thenAnswer((_) async => throw const LocationPermissionDeniedFailure());
    expect((await settle()).value, isA<ReportLocationPermissionDenied>());

    container.invalidate(reportLocationControllerProvider);
    when(() => repository.getCurrentLocation()).thenAnswer(
      (_) async =>
          throw const LocationPermissionDeniedFailure(permanently: true),
    );
    expect((await settle()).value, isA<ReportLocationPermanentlyDenied>());
  });

  group('requestPermission', () {
    setUp(() {
      when(() => repository.checkAvailability())
          .thenAnswer((_) async => _denied);
    });

    test('locates and becomes ready when granted', () async {
      when(() => repository.requestPermission())
          .thenAnswer((_) async => LocationPermissionState.granted);
      when(() => repository.getCurrentLocation()).thenAnswer((_) async => _fix);

      final subscription = container.listen(
        reportLocationControllerProvider,
        (_, _) {},
      );
      addTearDown(subscription.close);
      await container.read(reportLocationControllerProvider.future);

      await container
          .read(reportLocationControllerProvider.notifier)
          .requestPermission();

      expect(
        container.read(reportLocationControllerProvider).value,
        isA<ReportLocationReady>().having((state) => state.fix, 'fix', _fix),
      );
    });

    test('stays denied and permanently denied without locating', () async {
      final subscription = container.listen(
        reportLocationControllerProvider,
        (_, _) {},
      );
      addTearDown(subscription.close);
      await container.read(reportLocationControllerProvider.future);

      final notifier = container.read(
        reportLocationControllerProvider.notifier,
      );

      when(() => repository.requestPermission())
          .thenAnswer((_) async => LocationPermissionState.denied);
      await notifier.requestPermission();
      expect(
        container.read(reportLocationControllerProvider).value,
        isA<ReportLocationPermissionDenied>(),
      );

      when(() => repository.requestPermission())
          .thenAnswer((_) async => LocationPermissionState.deniedForever);
      await notifier.requestPermission();
      expect(
        container.read(reportLocationControllerProvider).value,
        isA<ReportLocationPermanentlyDenied>(),
      );
      verifyNever(() => repository.getCurrentLocation());
    });

    test('exposes locating failures as an async error', () async {
      when(() => repository.requestPermission())
          .thenAnswer((_) async => LocationPermissionState.granted);
      when(() => repository.getCurrentLocation())
          .thenAnswer((_) async => throw const LocationTimeoutFailure());

      final subscription = container.listen(
        reportLocationControllerProvider,
        (_, _) {},
      );
      addTearDown(subscription.close);
      await container.read(reportLocationControllerProvider.future);

      await container
          .read(reportLocationControllerProvider.notifier)
          .requestPermission();

      final state = container.read(reportLocationControllerProvider);
      expect(state.hasError, isTrue);
      expect(state.error, isA<LocationTimeoutFailure>());
    });
  });

  test(
    'refresh recovers after the user enables services or permission',
    () async {
      when(() => repository.checkAvailability())
          .thenAnswer((_) async => _serviceOff);
      keepAlive();
      await container.read(reportLocationControllerProvider.future);
      expect(
        container.read(reportLocationControllerProvider).value,
        isA<ReportLocationServiceDisabled>(),
      );

      when(() => repository.checkAvailability())
          .thenAnswer((_) async => _granted);
      when(() => repository.getCurrentLocation()).thenAnswer((_) async => _fix);

      await container.read(reportLocationControllerProvider.notifier).refresh();

      expect(
        container.read(reportLocationControllerProvider).value,
        isA<ReportLocationReady>().having((state) => state.fix, 'fix', _fix),
      );
    },
  );

  test('refresh exposes a failure as an async error', () async {
    when(() => repository.checkAvailability())
        .thenAnswer((_) async => _serviceOff);
    keepAlive();
    await container.read(reportLocationControllerProvider.future);

    when(() => repository.checkAvailability())
        .thenThrow(const UnexpectedFailure());

    await container.read(reportLocationControllerProvider.notifier).refresh();

    final state = container.read(reportLocationControllerProvider);
    expect(state.hasError, isTrue);
    expect(state.error, isA<UnexpectedFailure>());
  });

  test('refresh is ignored while a check is already in flight', () async {
    when(() => repository.checkAvailability())
        .thenAnswer((_) async => _serviceOff);
    keepAlive();
    await settle();

    final availability = Completer<LocationAvailability>();
    when(() => repository.checkAvailability())
        .thenAnswer((_) => availability.future);
    final notifier = container.read(reportLocationControllerProvider.notifier);

    final first = notifier.refresh();
    await pumpEventQueue();
    expect(container.read(reportLocationControllerProvider).isLoading, isTrue);
    await notifier.refresh();

    verify(() => repository.checkAvailability()).called(2);

    availability.complete(_granted);
    when(() => repository.getCurrentLocation()).thenAnswer((_) async => _fix);
    await first;

    expect(
      container.read(reportLocationControllerProvider).value,
      isA<ReportLocationReady>().having((state) => state.fix, 'fix', _fix),
    );
  });

  test('delegates opening app and location settings', () async {
    when(() => repository.openAppSettings()).thenAnswer((_) async => true);
    when(() => repository.openLocationSettings())
        .thenAnswer((_) async => false);

    when(() => repository.checkAvailability())
        .thenAnswer((_) async => _serviceOff);
    keepAlive();
    await settle();

    final notifier = container.read(reportLocationControllerProvider.notifier);
    expect(await notifier.openAppSettings(), isTrue);
    expect(await notifier.openLocationSettings(), isFalse);
  });

  test('disposing the provider mid-request does not throw', () async {
    final availability = Completer<LocationAvailability>();
    when(() => repository.checkAvailability())
        .thenAnswer((_) => availability.future);

    final local = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [locationRepositoryProvider.overrideWithValue(repository)],
    );
    local.listen(reportLocationControllerProvider, (_, _) {});
    local.dispose();

    availability.complete(_serviceOff);
    await pumpEventQueue();
  });
}
