import 'package:smart_dispatch_mobile/core/error/failure.dart';

/// Retries only failures that are likely to fix themselves.
Duration? retryPolicy(int retryCount, Object error) {
  if (retryCount >= 3) return null;

  return switch (error) {
    NoConnectionFailure() ||
    TimeoutFailure() => Duration(seconds: 1 << retryCount),
    _ => null,
  };
}
