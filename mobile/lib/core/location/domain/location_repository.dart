import 'package:smart_dispatch_mobile/core/location/domain/location_availability.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_fix.dart';

/// Device location access, permission and current fix.
abstract interface class LocationRepository {
  /// Reads the service and permission state without prompting the user.
  Future<LocationAvailability> checkAvailability();

  /// Asks the operating system for foreground location permission.
  Future<LocationPermissionState> requestPermission();

  /// Returns the best fix available within a short window.
  ///
  /// Throws a location failure when the service is off, permission is denied
  /// or no fix arrives in time.
  Future<LocationFix> getCurrentLocation();

  Future<bool> openAppSettings();

  Future<bool> openLocationSettings();
}
