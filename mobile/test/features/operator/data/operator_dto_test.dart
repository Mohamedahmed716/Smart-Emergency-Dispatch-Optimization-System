import 'package:flutter_test/flutter_test.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/features/operator/data/dtos/operator_dto.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/operator_status.dart';

Map<String, Object?> _json({
  String status = 'available',
  Object? lat = 24.713552,
  Object? lng = 46.675297,
  Object? activeAssignmentId,
  Object? activeIncidentId,
}) => {
  'userId': 7,
  'name': 'Sam Operator',
  'email': 'sam@example.com',
  'status': status,
  'lat': lat,
  'lng': lng,
  'updatedAt': null,
  'activeAssignmentId': activeAssignmentId,
  'activeIncidentId': activeIncidentId,
};

void main() {
  group('OperatorDto.toEntity', () {
    test('maps an available operator with a location', () {
      final operator = OperatorDto.fromJson(_json()).toEntity();

      expect(operator.id, 7);
      expect(operator.name, 'Sam Operator');
      expect(operator.email, 'sam@example.com');
      expect(operator.status, OperatorStatus.available);
      expect(
        operator.location,
        GeoPoint(latitude: 24.713552, longitude: 46.675297),
      );
      expect(operator.activeAssignmentId, isNull);
      expect(operator.activeIncidentId, isNull);
    });

    test('maps an off-duty operator without a location', () {
      final operator = OperatorDto.fromJson(
        _json(status: 'off_duty', lat: null, lng: null),
      ).toEntity();

      expect(operator.status, OperatorStatus.offDuty);
      expect(operator.location, isNull);
    });

    test('maps an on-mission operator with active assignment fields', () {
      final operator = OperatorDto.fromJson(
        _json(
          status: 'on_mission',
          activeAssignmentId: 11,
          activeIncidentId: 3,
        ),
      ).toEntity();

      expect(operator.status, OperatorStatus.onMission);
      expect(operator.status.isOnDuty, isTrue);
      expect(operator.activeAssignmentId, 11);
      expect(operator.activeIncidentId, 3);
    });

    test('rejects an unknown status', () {
      expect(
        () => OperatorDto.fromJson(_json(status: 'busy')).toEntity(),
        throwsFormatException,
      );
    });

    test('rejects a location with only one coordinate', () {
      expect(
        () => OperatorDto.fromJson(_json(lat: null)).toEntity(),
        throwsFormatException,
      );
      expect(
        () => OperatorDto.fromJson(_json(lng: null)).toEntity(),
        throwsFormatException,
      );
    });

    test('rejects out-of-range coordinates', () {
      expect(
        () => OperatorDto.fromJson(_json(lat: 91)).toEntity(),
        throwsFormatException,
      );
    });
  });
}
