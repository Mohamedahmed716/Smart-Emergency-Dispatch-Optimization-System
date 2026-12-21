import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/location/data/location_providers.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_availability.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_repository.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/report_location_state.dart';

part 'generated/report_location_controller.g.dart';

@riverpod
class ReportLocationController extends _$ReportLocationController {
  @override
  Future<ReportLocationState> build() => _resolve();

  LocationRepository get _repository => ref.read(locationRepositoryProvider);

  Future<ReportLocationState> _resolve() async {
    final availability = await _repository.checkAvailability();
    if (!availability.serviceEnabled) {
      return const ReportLocationServiceDisabled();
    }
    return switch (availability.permission) {
      LocationPermissionState.granted => await _locate(),
      LocationPermissionState.denied => const ReportLocationPermissionDenied(),
      LocationPermissionState.deniedForever =>
        const ReportLocationPermanentlyDenied(),
    };
  }

  Future<ReportLocationState> _locate() async {
    try {
      return ReportLocationReady(await _repository.getCurrentLocation());
    } on LocationServiceDisabledFailure {
      return const ReportLocationServiceDisabled();
    } on LocationPermissionDeniedFailure catch (failure) {
      return failure.permanently
          ? const ReportLocationPermanentlyDenied()
          : const ReportLocationPermissionDenied();
    }
  }

  Future<void> refresh() async {
    if (state.isLoading) return;
    state = const AsyncLoading();
    final result = await AsyncValue.guard(_resolve);
    if (!ref.mounted) return;
    state = result;
  }

  Future<void> requestPermission() async {
    if (state.isLoading) return;
    state = const AsyncLoading();
    final result = await AsyncValue.guard(() async {
      final permission = await _repository.requestPermission();
      return switch (permission) {
        LocationPermissionState.granted => await _locate(),
        LocationPermissionState.denied =>
          const ReportLocationPermissionDenied(),
        LocationPermissionState.deniedForever =>
          const ReportLocationPermanentlyDenied(),
      };
    });
    if (!ref.mounted) return;
    state = result;
  }

  Future<bool> openAppSettings() => _repository.openAppSettings();

  Future<bool> openLocationSettings() => _repository.openLocationSettings();
}
