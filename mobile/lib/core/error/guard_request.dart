import 'package:dio/dio.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:smart_dispatch_mobile/core/error/dio_failure_mapper.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';

/// Runs a repository request and throws a [Failure] if it goes wrong.
Future<T> guardRequest<T>(Future<T> Function() request) async {
  try {
    return await request();
  } on DioException catch (e, stackTrace) {
    Error.throwWithStackTrace(
      mapDioExceptionToFailure(e, stackTrace),
      stackTrace,
    );
  } on CheckedFromJsonException catch (e, stackTrace) {
    Error.throwWithStackTrace(
      SerializationFailure(cause: e, stackTrace: stackTrace),
      stackTrace,
    );
  } on FormatException catch (e, stackTrace) {
    Error.throwWithStackTrace(
      SerializationFailure(cause: e, stackTrace: stackTrace),
      stackTrace,
    );
  } on TypeError catch (e, stackTrace) {
    Error.throwWithStackTrace(
      SerializationFailure(cause: e, stackTrace: stackTrace),
      stackTrace,
    );
  }
}
