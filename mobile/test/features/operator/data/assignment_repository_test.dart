import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_client.dart';
import 'package:smart_dispatch_mobile/features/operator/data/data_sources/assignment_remote_data_source.dart';
import 'package:smart_dispatch_mobile/features/operator/data/data_sources/assignment_realtime_data_source.dart';
import 'package:smart_dispatch_mobile/features/operator/data/dtos/assignment_dto.dart';
import 'package:smart_dispatch_mobile/features/operator/data/dtos/mission_incident_dto.dart';
import 'package:smart_dispatch_mobile/features/operator/data/repositories/assignment_repository_impl.dart';

class MockAssignmentRemote extends Mock implements AssignmentRemoteDataSource {}

class MockRealtimeClient extends Mock implements RealtimeClient {}

AssignmentDto _dto() => AssignmentDto(
  id: 11,
  incidentId: 12,
  operatorId: 7,
  operatorName: 'Sam Operator',
  status: 'assigned',
  incident: MissionIncidentDto(
    id: 12,
    citizenId: 3,
    lat: 24.713552,
    lng: 46.675297,
    severity: 4,
    description: 'Car crash',
    status: 'assigned',
    createdAt: DateTime.utc(2026, 12, 21, 10, 15, 30),
  ),
);

void main() {
  late MockAssignmentRemote remote;
  late AssignmentRepositoryImpl repository;

  setUp(() {
    remote = MockAssignmentRemote();
    repository = AssignmentRepositoryImpl(
      remote,
      AssignmentRealtimeDataSource(MockRealtimeClient()),
    );
  });

  test('maps a DTO to an assignment', () async {
    when(() => remote.getActive()).thenAnswer((_) async => _dto());

    final assignment = await repository.getActive();

    expect(assignment!.id, 11);
    expect(assignment.incident.id, 12);
  });

  test('maps a null data-source result (204 idle) to null', () async {
    when(() => remote.getActive()).thenAnswer((_) async => null);

    expect(await repository.getActive(), isNull);
  });

  test('propagates failures instead of returning null', () async {
    when(() => remote.getActive()).thenThrow(const NoConnectionFailure());

    await expectLater(
      repository.getActive(),
      throwsA(isA<NoConnectionFailure>()),
    );
  });

  test('maps malformed payloads to a serialization failure', () async {
    when(() => remote.getActive()).thenThrow(const FormatException('bad'));

    await expectLater(
      repository.getActive(),
      throwsA(isA<SerializationFailure>()),
    );
  });
}
