/// Foreground location permission as reported by the operating system.
enum LocationPermissionState { granted, denied, deniedForever }

/// Device location readiness without prompting the user.
final class LocationAvailability {
  const LocationAvailability({
    required this.serviceEnabled,
    required this.permission,
  });

  final bool serviceEnabled;
  final LocationPermissionState permission;

  @override
  bool operator ==(Object other) =>
      other is LocationAvailability &&
      other.serviceEnabled == serviceEnabled &&
      other.permission == permission;

  @override
  int get hashCode => Object.hash(serviceEnabled, permission);
}
