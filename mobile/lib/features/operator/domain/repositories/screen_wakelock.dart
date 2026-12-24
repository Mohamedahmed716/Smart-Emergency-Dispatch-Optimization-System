/// Keeps the device screen awake while the operator is on duty.
///
/// Presentation depends only on this port; the wakelock_plus plugin
/// lives behind it in the data layer.
abstract interface class ScreenWakelock {
  Future<void> enable();

  Future<void> disable();
}
