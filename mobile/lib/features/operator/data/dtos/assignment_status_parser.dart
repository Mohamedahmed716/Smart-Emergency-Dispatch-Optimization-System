import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment_status.dart';

/// Keeps the backend's assignment status strings in the data layer.
AssignmentStatus? parseAssignmentStatus(String value) => switch (value) {
  'assigned' => AssignmentStatus.assigned,
  'arrived' => AssignmentStatus.arrived,
  'resolved' => AssignmentStatus.resolved,
  _ => null,
};
