import 'package:smart_dispatch_mobile/core/error/failure.dart';

/// Snapshot of the foreground location sender.
final class OperatorLocationState {
  const OperatorLocationState({
    this.isRunning = false,
    this.consecutiveFailures = 0,
    this.blockedFailure,
  });

  /// Consecutive send failures at which the subtle banner appears.
  static const int failureBannerThreshold = 3;

  final bool isRunning;
  final int consecutiveFailures;

  /// Set when location permission/service stopped the sender.
  final Failure? blockedFailure;

  bool get showNotSending =>
      blockedFailure == null && consecutiveFailures >= failureBannerThreshold;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OperatorLocationState &&
          isRunning == other.isRunning &&
          consecutiveFailures == other.consecutiveFailures &&
          blockedFailure == other.blockedFailure;

  @override
  int get hashCode =>
      Object.hash(isRunning, consecutiveFailures, blockedFailure);
}
