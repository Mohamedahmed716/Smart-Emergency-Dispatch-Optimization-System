import 'package:smart_dispatch_mobile/core/error/guard_request.dart';
import 'package:smart_dispatch_mobile/features/operator/data/data_sources/assignment_realtime_data_source.dart';
import 'package:smart_dispatch_mobile/features/operator/data/data_sources/assignment_remote_data_source.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/repositories/assignment_repository.dart';

final class AssignmentRepositoryImpl implements AssignmentRepository {
  const AssignmentRepositoryImpl(this._remote, this._realtime);

  final AssignmentRemoteDataSource _remote;
  final AssignmentRealtimeDataSource _realtime;

  @override
  Future<Assignment?> getActive() => guardRequest(() async {
    final dto = await _remote.getActive();
    return dto?.toEntity();
  });

  @override
  Stream<Assignment> watchAssignmentCreated(int operatorId) =>
      _realtime.assignmentsCreated('/topic/operator.$operatorId');
}
