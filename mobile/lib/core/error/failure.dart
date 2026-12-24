sealed class Failure implements Exception {
  const Failure();

  String get code;

  String get message;

  Object? get cause => null;

  StackTrace? get stackTrace => null;

  Map<String, Object?> get context => const {};

  @override
  String toString() {
    final buffer = StringBuffer('$code: $message');

    if (context.isNotEmpty) {
      buffer.write('\n  context: $context');
    }

    if (cause != null) {
      buffer.write('\n  caused by: $cause');
    }

    if (stackTrace != null) {
      buffer.write('\n$stackTrace');
    }

    return buffer.toString();
  }
}

sealed class NetworkFailure extends Failure {
  const NetworkFailure({required this.message, this.cause, this.stackTrace});

  @override
  final String message;

  @override
  final Object? cause;

  @override
  final StackTrace? stackTrace;
}

final class NoConnectionFailure extends NetworkFailure {
  const NoConnectionFailure({
    super.message = 'No internet connection available.',
    super.cause,
    super.stackTrace,
  });

  @override
  String get code => 'network.no_connection';

  @override
  Map<String, Object?> get context => const {};
}

final class TimeoutFailure extends NetworkFailure {
  const TimeoutFailure({
    this.timeoutStage,
    super.message = 'The request timed out. Please try again.',
    super.cause,
    super.stackTrace,
  });

  final String? timeoutStage;

  @override
  String get code => 'network.timeout';

  @override
  Map<String, Object?> get context => {
    if (timeoutStage != null) 'timeoutStage': timeoutStage,
  };
}

final class RequestCancelledFailure extends NetworkFailure {
  const RequestCancelledFailure({
    super.message = 'The request was cancelled.',
    super.cause,
    super.stackTrace,
  });

  @override
  String get code => 'network.request_cancelled';
}

final class ConnectionSecurityFailure extends NetworkFailure {
  const ConnectionSecurityFailure({
    super.message = 'Unable to establish a secure connection.',
    super.cause,
    super.stackTrace,
  });

  @override
  String get code => 'network.connection_security';
}

sealed class HttpFailure extends Failure {
  const HttpFailure({required this.message, this.cause, this.stackTrace});

  int get statusCode;

  @override
  final String message;

  @override
  final Object? cause;

  @override
  final StackTrace? stackTrace;

  @override
  Map<String, Object?> get context => {'statusCode': statusCode};
}

final class ServerFailure extends HttpFailure {
  const ServerFailure({
    required this.statusCode,
    super.message = 'A server error occurred.',
    super.cause,
    super.stackTrace,
  });

  @override
  final int statusCode;

  @override
  String get code => 'server';
}

final class UnauthorizedFailure extends HttpFailure {
  const UnauthorizedFailure({
    super.message = 'Your session has expired. Please sign in again.',
    super.cause,
    super.stackTrace,
  });

  @override
  int get statusCode => 401;

  @override
  String get code => 'unauthorized';
}

final class InvalidCredentialsFailure extends HttpFailure {
  const InvalidCredentialsFailure({
    super.message = 'Invalid email or password.',
    super.cause,
    super.stackTrace,
  });

  @override
  int get statusCode => 401;

  @override
  String get code => 'invalid_credentials';
}

final class EmailAlreadyExistsFailure extends HttpFailure {
  const EmailAlreadyExistsFailure({
    super.message = 'An account with this email already exists.',
    super.cause,
    super.stackTrace,
  });

  @override
  int get statusCode => 409;

  @override
  String get code => 'email_exists';

  @override
  Map<String, Object?> get context => {
    'statusCode': statusCode,
    'serverCode': 'EMAIL_EXISTS',
  };
}

final class ConflictFailure extends HttpFailure {
  const ConflictFailure({
    this.serverCode,
    super.message = 'The request conflicts with the current state.',
    super.cause,
    super.stackTrace,
  });

  /// The backend's error code, for screens that need a specific message.
  final String? serverCode;

  @override
  int get statusCode => 409;

  @override
  String get code => 'conflict';

  @override
  Map<String, Object?> get context => {
    'statusCode': statusCode,
    if (serverCode != null) 'serverCode': serverCode,
  };
}

final class ForbiddenFailure extends HttpFailure {
  const ForbiddenFailure({
    super.message = 'You do not have permission to perform this action.',
    super.cause,
    super.stackTrace,
  });

  @override
  int get statusCode => 403;

  @override
  String get code => 'forbidden';
}

final class NotFoundFailure extends HttpFailure {
  const NotFoundFailure({
    super.message = 'The requested resource was not found.',
    super.cause,
    super.stackTrace,
  });

  @override
  int get statusCode => 404;

  @override
  String get code => 'not_found';
}

final class ValidationFailure extends HttpFailure {
  const ValidationFailure({
    this.statusCode = 422,
    super.message = 'Please check your input and try again.',
    super.cause,
    super.stackTrace,
  });

  @override
  final int statusCode;

  @override
  String get code => 'validation';
}

final class RateLimitFailure extends HttpFailure {
  const RateLimitFailure({
    this.retryAfter,
    super.message = 'Too many requests. Please wait a moment and try again.',
    super.cause,
    super.stackTrace,
  });

  @override
  int get statusCode => 429;

  final Duration? retryAfter;

  @override
  String get code => 'rate_limit';

  @override
  Map<String, Object?> get context => {
    'statusCode': statusCode,
    if (retryAfter != null) 'retryAfterSeconds': retryAfter!.inSeconds,
  };
}

final class SerializationFailure extends Failure {
  const SerializationFailure({
    this.message = 'Unable to process the response from the server.',
    this.cause,
    this.stackTrace,
  });

  @override
  String get code => 'serialization';

  @override
  final String message;

  @override
  final Object? cause;

  @override
  final StackTrace? stackTrace;
}

final class UnexpectedFailure extends Failure {
  const UnexpectedFailure({
    this.message = 'Something went wrong. Please try again.',
    this.cause,
    this.stackTrace,
  });

  @override
  String get code => 'unexpected';

  @override
  final String message;

  @override
  final Object? cause;

  @override
  final StackTrace? stackTrace;
}

sealed class LocationFailure extends Failure {
  const LocationFailure({required this.message, this.cause, this.stackTrace});

  @override
  final String message;

  @override
  final Object? cause;

  @override
  final StackTrace? stackTrace;
}

final class LocationServiceDisabledFailure extends LocationFailure {
  const LocationServiceDisabledFailure({
    super.message = 'Location services are turned off.',
    super.cause,
    super.stackTrace,
  });

  @override
  String get code => 'location.service_disabled';
}

final class LocationPermissionDeniedFailure extends LocationFailure {
  const LocationPermissionDeniedFailure({
    this.permanently = false,
    super.message = 'Location permission was denied.',
    super.cause,
    super.stackTrace,
  });

  /// True when the user can only grant it from the system settings.
  final bool permanently;

  @override
  String get code => 'location.permission_denied';

  @override
  Map<String, Object?> get context => {'permanently': permanently};
}

final class LocationTimeoutFailure extends LocationFailure {
  const LocationTimeoutFailure({
    super.message = 'Could not get your location in time.',
    super.cause,
    super.stackTrace,
  });

  @override
  String get code => 'location.timeout';
}

final class InaccurateLocationFailure extends LocationFailure {
  const InaccurateLocationFailure({
    super.message = 'The current location is not accurate enough.',
    super.cause,
    super.stackTrace,
  });

  @override
  String get code => 'location.inaccurate';
}
