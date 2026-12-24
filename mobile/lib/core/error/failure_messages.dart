import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

String failureMessage(Failure failure, AppLocalizations l10n) =>
    switch (failure) {
      NoConnectionFailure() => l10n.noConnectionFailure,
      TimeoutFailure() => l10n.timeoutFailure,
      RequestCancelledFailure() => l10n.requestCancelledFailure,
      ConnectionSecurityFailure() => l10n.connectionSecurityFailure,
      UnauthorizedFailure() => l10n.unauthorizedFailure,
      InvalidCredentialsFailure() => l10n.invalidCredentialsFailure,
      EmailAlreadyExistsFailure() => l10n.emailAlreadyExistsFailure,
      ConflictFailure() => l10n.conflictFailure,
      ForbiddenFailure() => l10n.forbiddenFailure,
      NotFoundFailure() => l10n.notFoundFailure,
      ValidationFailure() => l10n.validationFailure,
      RateLimitFailure() => l10n.rateLimitFailure,
      ServerFailure() => l10n.serverFailure,
      SerializationFailure() => l10n.serializationFailure,
      LocationServiceDisabledFailure() => l10n.locationServiceDisabledFailure,
      LocationPermissionDeniedFailure() => l10n.locationPermissionDeniedFailure,
      LocationTimeoutFailure() => l10n.locationTimeoutFailure,
      InaccurateLocationFailure() => l10n.inaccurateLocationFailure,
      UnexpectedFailure() => l10n.unexpectedFailure,
    };
