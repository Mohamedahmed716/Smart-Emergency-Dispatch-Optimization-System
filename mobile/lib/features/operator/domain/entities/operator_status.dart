/// Backend duty states for an operator.
enum OperatorStatus { offDuty, available, onMission }

extension OperatorStatusX on OperatorStatus {
  /// True while the operator can be dispatched and publishes location:
  /// idle-available or already on a mission.
  bool get isOnDuty => this != OperatorStatus.offDuty;
}
