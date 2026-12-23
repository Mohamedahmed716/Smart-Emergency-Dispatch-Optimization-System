import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment_page.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment_status.dart';

/// The signed-in operator's server-side assignments.
abstract interface class AssignmentRepository {
  /// Returns the operator's active assignment, or null when idle
  /// (the server answers 204 with no body).
  Future<Assignment?> getActive();

  /// Lists the signed-in operator's assignments, newest first.
  Future<AssignmentPage> getMine({
    int page = 1,
    int limit = 20,
    AssignmentStatus? status,
  });

  /// Marks the assignment as arrived and returns the updated assignment.
  Future<Assignment> arrive(int id);

  /// Marks the assignment as resolved and returns the updated assignment.
  Future<Assignment> resolve(int id);

  /// Streams `assignment:created` events for [operatorId]. Malformed
  /// payloads are forwarded as stream errors so callers can refetch.
  Stream<Assignment> watchAssignmentCreated(int operatorId);
}
