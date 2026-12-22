import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment.dart';

/// The signed-in operator's server-side assignments.
abstract interface class AssignmentRepository {
  /// Returns the operator's active assignment, or null when idle
  /// (the server answers 204 with no body).
  Future<Assignment?> getActive();

  /// Streams `assignment:created` events for [operatorId]. Malformed
  /// payloads are forwarded as stream errors so callers can refetch.
  Stream<Assignment> watchAssignmentCreated(int operatorId);
}
