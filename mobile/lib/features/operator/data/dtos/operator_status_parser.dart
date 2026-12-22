import 'package:smart_dispatch_mobile/features/operator/domain/entities/operator_status.dart';

/// Keeps the backend's status strings in the data layer.
OperatorStatus? parseOperatorStatus(String value) => switch (value) {
  'off_duty' => OperatorStatus.offDuty,
  'available' => OperatorStatus.available,
  'on_mission' => OperatorStatus.onMission,
  _ => null,
};

/// Wire value for a status the user can request.
String operatorStatusToWire(OperatorStatus status) => switch (status) {
  OperatorStatus.offDuty => 'off_duty',
  OperatorStatus.available => 'available',
  OperatorStatus.onMission => throw FormatException(
    'Cannot set operator status to on_mission',
  ),
};
