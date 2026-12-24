import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/operator.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/operator_status.dart';

/// Duty status and location publishing for the signed-in operator.
abstract interface class OperatorRepository {
  /// Returns the signed-in operator as the server sees them now.
  Future<Operator> getMe();

  /// Changes duty status and returns the operator as the server stored it.
  ///
  /// Throws a conflict failure while the operator is on a mission.
  Future<Operator> setStatus(OperatorStatus status);

  /// Publishes one location fix. Fire-and-forget by design: the sender
  /// surfaces only repeated failures.
  Future<void> sendLocation(GeoPoint point);
}
