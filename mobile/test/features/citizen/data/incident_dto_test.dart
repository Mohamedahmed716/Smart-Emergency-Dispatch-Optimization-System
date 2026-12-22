import 'package:flutter_test/flutter_test.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/dtos/incident_dto.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/dtos/incident_page_dto.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident_status.dart';

Map<String, Object?> _json({
  Object? id = 12,
  Object? lat = 24.713552,
  Object? lng = 46.675297,
  Object? severity = 4,
  Object? description = 'Car crash at the intersection',
  Object? status = 'pending',
  Object? createdAt = '2026-12-21T10:15:30.123Z',
}) => {
  'id': id,
  'citizenId': 3,
  'lat': lat,
  'lng': lng,
  'severity': severity,
  'description': description,
  'status': status,
  'effectivePriority': 10.5,
  'createdAt': createdAt,
  'assignedAt': null,
  'arrivedAt': null,
  'resolvedAt': null,
  'assignment': null,
  'newServerField': true,
};

void main() {
  group('IncidentDto', () {
    test('parses the 201 response and maps it to an entity', () {
      final dto = IncidentDto.fromJson(_json());

      expect(dto.id, 12);
      expect(dto.lat, 24.713552);
      expect(dto.lng, 46.675297);
      expect(dto.severity, 4);
      expect(dto.description, 'Car crash at the intersection');
      expect(dto.status, 'pending');
      expect(dto.createdAt, DateTime.utc(2026, 12, 21, 10, 15, 30, 123));

      final incident = dto.toEntity();
      expect(incident.id, 12);
      expect(
        incident.location,
        GeoPoint(latitude: 24.713552, longitude: 46.675297),
      );
      expect(incident.severity, Severity(4));
      expect(incident.description, 'Car crash at the intersection');
      expect(incident.status, IncidentStatus.pending);
      expect(incident.createdAt, dto.createdAt.toLocal());
    });

    test('accepts integer coordinates from JSON', () {
      final dto = IncidentDto.fromJson(_json(lat: 24, lng: 46));

      expect(dto.lat, 24.0);
      expect(dto.lng, 46.0);
      expect(dto.toEntity().location, GeoPoint(latitude: 24, longitude: 46));
    });

    test('maps every backend status string', () {
      final cases = {
        'pending': IncidentStatus.pending,
        'assigned': IncidentStatus.assigned,
        'arrived': IncidentStatus.arrived,
        'resolved': IncidentStatus.resolved,
      };
      for (final entry in cases.entries) {
        final dto = IncidentDto.fromJson(_json(status: entry.key));
        expect(dto.toEntity().status, entry.value);
      }
    });

    test('rejects an unknown status', () {
      final dto = IncidentDto.fromJson(_json(status: 'dispatched'));

      expect(dto.toEntity, throwsFormatException);
    });

    test('parses lifecycle timestamps and the assignment summary', () {
      final json = _json(status: 'arrived')
        ..['assignedAt'] = '2026-12-21T10:16:00Z'
        ..['arrivedAt'] = '2026-12-21T10:25:00Z'
        ..['resolvedAt'] = null
        ..['assignment'] = {
          'assignmentId': 7,
          'operatorId': 4,
          'operatorName': 'Sara',
          'status': 'arrived',
          'assignedAt': '2026-12-21T10:16:00Z',
          'arrivedAt': '2026-12-21T10:25:00Z',
          'resolvedAt': null,
        };

      final incident = IncidentDto.fromJson(json).toEntity();

      expect(incident.assignedAt, DateTime.utc(2026, 12, 21, 10, 16).toLocal());
      expect(incident.arrivedAt, DateTime.utc(2026, 12, 21, 10, 25).toLocal());
      expect(incident.resolvedAt, isNull);
      final assignment = incident.assignment!;
      expect(assignment.assignmentId, 7);
      expect(assignment.operatorId, 4);
      expect(assignment.operatorName, 'Sara');
      expect(assignment.status, IncidentStatus.arrived);
      expect(assignment.assignedAt, incident.assignedAt);
      expect(assignment.arrivedAt, incident.arrivedAt);
      expect(assignment.resolvedAt, isNull);
    });

    test('rejects an unknown assignment status', () {
      final json = _json(status: 'assigned')
        ..['assignment'] = {
          'assignmentId': 7,
          'operatorId': 4,
          'operatorName': 'Sara',
          'status': 'dispatched',
        };

      expect(IncidentDto.fromJson(json).toEntity, throwsFormatException);
    });

    test('rejects severity values outside 1-5', () {
      for (final value in [0, 6, -1]) {
        final dto = IncidentDto.fromJson(_json(severity: value));
        expect(dto.toEntity, throwsFormatException);
      }
    });

    test('rejects out-of-range coordinates', () {
      expect(
        IncidentDto.fromJson(_json(lat: 90.1)).toEntity,
        throwsFormatException,
      );
      expect(
        IncidentDto.fromJson(_json(lng: -180.1)).toEntity,
        throwsFormatException,
      );
    });

    test('throws when a required field is missing', () {
      for (final field in [
        'id',
        'lat',
        'lng',
        'severity',
        'description',
        'status',
        'createdAt',
      ]) {
        final json = _json()..remove(field);
        expect(
          () => IncidentDto.fromJson(json),
          throwsA(isA<CheckedFromJsonException>()),
          reason: 'missing $field',
        );
      }
    });

    test('throws when a field has the wrong type', () {
      expect(
        () => IncidentDto.fromJson(_json(severity: 'high')),
        throwsA(isA<CheckedFromJsonException>()),
      );
      expect(
        () => IncidentDto.fromJson(_json(createdAt: 42)),
        throwsA(isA<CheckedFromJsonException>()),
      );
    });

    test('serializes with backend field names', () {
      final json = IncidentDto.fromJson(_json()).toJson();

      expect(json, {
        'id': 12,
        'lat': 24.713552,
        'lng': 46.675297,
        'severity': 4,
        'description': 'Car crash at the intersection',
        'status': 'pending',
        'createdAt': '2026-12-21T10:15:30.123Z',
      });
    });
  });

  group('IncidentPageDto', () {
    test('parses a page of incidents and maps every item', () {
      final dto = IncidentPageDto.fromJson({
        'items': [_json(id: 12), _json(id: 9, status: 'assigned')],
        'page': 1,
        'limit': 20,
        'total': 2,
      });

      expect(dto.page, 1);
      expect(dto.limit, 20);
      expect(dto.total, 2);
      expect(dto.items, hasLength(2));

      final page = dto.toEntity();
      expect(page.page, 1);
      expect(page.limit, 20);
      expect(page.total, 2);
      expect(page.items.map((item) => item.id), [12, 9]);
      expect(page.items.last.status, IncidentStatus.assigned);
    });

    test('parses an empty page', () {
      final page = IncidentPageDto.fromJson({
        'items': <Object?>[],
        'page': 1,
        'limit': 5,
        'total': 0,
      }).toEntity();

      expect(page.items, isEmpty);
      expect(page.total, 0);
    });

    test('throws when page fields are missing', () {
      expect(
        () => IncidentPageDto.fromJson({'items': <Object?>[]}),
        throwsA(isA<CheckedFromJsonException>()),
      );
    });

    test('propagates malformed items when mapping to entities', () {
      final dto = IncidentPageDto.fromJson({
        'items': [_json(status: 'unknown')],
        'page': 1,
        'limit': 20,
        'total': 1,
      });

      expect(dto.toEntity, throwsFormatException);
    });
  });
}
