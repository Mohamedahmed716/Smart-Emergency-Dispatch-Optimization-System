import 'package:smart_dispatch_mobile/core/error/guard_request.dart';
import 'package:smart_dispatch_mobile/features/operator/data/data_sources/assignment_realtime_data_source.dart';
import 'package:smart_dispatch_mobile/features/operator/data/data_sources/assignment_remote_data_source.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment_page.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment_status.dart';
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
  Future<AssignmentPage> getMine({
    int page = 1,
    int limit = 20,
    AssignmentStatus? status,
  }) => guardRequest(() async {
    final dto = await _remote.getMine(
      page: page,
      limit: limit,
      status: status?.name,
    );
    return dto.toEntity();
  });

  @override
  Future<Assignment> arrive(int id) =>
      guardRequest(() async => (await _remote.arrive(id)).toEntity());

  @override
  Future<Assignment> resolve(int id) =>
      guardRequest(() async => (await _remote.resolve(id)).toEntity());

  @override
  Stream<Assignment> watchAssignmentCreated(int operatorId) =>
      _realtime.assignmentsCreated('/topic/operator.$operatorId');
}
