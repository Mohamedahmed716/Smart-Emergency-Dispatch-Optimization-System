import 'package:smart_dispatch_mobile/features/operator/domain/repositories/screen_wakelock.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// wakelock_plus behind the [ScreenWakelock] port.
class WakelockDataSource implements ScreenWakelock {
  const WakelockDataSource();

  @override
  Future<void> enable() => WakelockPlus.enable();

  @override
  Future<void> disable() => WakelockPlus.disable();
}
