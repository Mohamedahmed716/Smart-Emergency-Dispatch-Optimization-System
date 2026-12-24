import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/operator_status.dart';

/// The signed-in operator as the server sees them now.
final class Operator {
  const Operator({
    required this.id,
    required this.name,
    required this.email,
    required this.status,
    this.location,
    this.activeAssignmentId,
    this.activeIncidentId,
  });

  final int id;
  final String name;
  final String email;
  final OperatorStatus status;

  /// Last location the server has for this operator, if any was sent.
  final GeoPoint? location;

  final int? activeAssignmentId;
  final int? activeIncidentId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Operator &&
          id == other.id &&
          name == other.name &&
          email == other.email &&
          status == other.status &&
          location == other.location &&
          activeAssignmentId == other.activeAssignmentId &&
          activeIncidentId == other.activeIncidentId;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    email,
    status,
    location,
    activeAssignmentId,
    activeIncidentId,
  );
}
