import 'package:flutter_test/flutter_test.dart';
import 'package:smart_dispatch_mobile/core/domain/incident_status.dart';
import 'package:smart_dispatch_mobile/features/operator/data/dtos/assignment_dto.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment_status.dart';

Map<String, Object?> _assignmentJson({
  String status = 'assigned',
  String incidentStatus = 'assigned',
  int severity = 4,
  double lat = 24.713552,
}) => {
  'id': 11,
  'incidentId': 12,
  'operatorId': 7,
  'operatorName': 'Sam Operator',
  'status': status,
  'assignedAt': '2026-12-21T10:16:00Z',
  'arrivedAt': null,
  'resolvedAt': null,
  'incident': {
    'id': 12,
    'citizenId': 3,
    'lat': lat,
    'lng': 46.675297,
    'severity': severity,
    'description': 'Car crash',
    'status': incidentStatus,
    'createdAt': '2026-12-21T10:15:30.123Z',
  },
};

void main() {
  test('maps the full assignment payload', () {
    final assignment = AssignmentDto.fromJson(_assignmentJson()).toEntity();

    expect(assignment.id, 11);
    expect(assignment.incidentId, 12);
    expect(assignment.operatorId, 7);
    expect(assignment.operatorName, 'Sam Operator');
    expect(assignment.status, AssignmentStatus.assigned);
    expect(assignment.assignedAt, isNotNull);
    expect(assignment.arrivedAt, isNull);
    expect(assignment.incident.location.latitude, 24.713552);
    expect(assignment.incident.location.longitude, 46.675297);
    expect(assignment.incident.severity.value, 4);
    expect(assignment.incident.status, IncidentStatus.assigned);
    expect(assignment.incident.description, 'Car crash');
  });

  test('maps arrived and resolved statuses and timestamps', () {
    final arrived = AssignmentDto.fromJson(_assignmentJson(status: 'arrived'))
        .toEntity();
    expect(arrived.status, AssignmentStatus.arrived);

    final json = _assignmentJson(status: 'resolved', incidentStatus: 'resolved')
      ..['arrivedAt'] = '2026-12-21T10:20:00Z'
      ..['resolvedAt'] = '2026-12-21T10:40:00Z';
    final resolved = AssignmentDto.fromJson(json).toEntity();
    expect(resolved.status, AssignmentStatus.resolved);
    expect(resolved.arrivedAt, isNotNull);
    expect(resolved.resolvedAt, isNotNull);
    expect(resolved.incident.status, IncidentStatus.resolved);
  });

  test('tolerates unknown fields', () {
    final json = _assignmentJson()
      ..['brandNewField'] = 'new'
      ..['incident'] = {
        ..._assignmentJson()['incident']! as Map<String, Object?>,
        'anotherNewField': 1,
      };
    final assignment = AssignmentDto.fromJson(json).toEntity();
    expect(assignment.id, 11);
  });

  test('rejects an unknown assignment status', () {
    expect(
      () =>
          AssignmentDto.fromJson(_assignmentJson(status: 'enroute')).toEntity(),
      throwsFormatException,
    );
  });

  test('rejects an unknown incident status', () {
    expect(
      () =>
          AssignmentDto.fromJson(_assignmentJson(incidentStatus: 'closed'))
              .toEntity(),
      throwsFormatException,
    );
  });

  test('rejects an out-of-range severity', () {
    expect(
      () => AssignmentDto.fromJson(_assignmentJson(severity: 9)).toEntity(),
      throwsFormatException,
    );
  });

  test('rejects out-of-range coordinates', () {
    expect(
      () => AssignmentDto.fromJson(_assignmentJson(lat: 91)).toEntity(),
      throwsFormatException,
    );
  });

  test('rejects a missing incident', () {
    final json = _assignmentJson()..remove('incident');
    expect(() => AssignmentDto.fromJson(json), throwsA(anything));
  });
}
