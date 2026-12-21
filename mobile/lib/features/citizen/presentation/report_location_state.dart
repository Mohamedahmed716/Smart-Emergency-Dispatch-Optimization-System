import 'package:smart_dispatch_mobile/core/location/domain/location_fix.dart';

/// Location states the report screen can settle into without an error.
sealed class ReportLocationState {
  const ReportLocationState();
}

final class ReportLocationReady extends ReportLocationState {
  const ReportLocationReady(this.fix);

  final LocationFix fix;
}

final class ReportLocationServiceDisabled extends ReportLocationState {
  const ReportLocationServiceDisabled();
}

final class ReportLocationPermissionDenied extends ReportLocationState {
  const ReportLocationPermissionDenied();
}

final class ReportLocationPermanentlyDenied extends ReportLocationState {
  const ReportLocationPermanentlyDenied();
}
