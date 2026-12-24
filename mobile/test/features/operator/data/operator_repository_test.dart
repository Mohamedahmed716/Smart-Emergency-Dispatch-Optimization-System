import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/features/operator/data/data_sources/operator_remote_data_source.dart';
import 'package:smart_dispatch_mobile/features/operator/data/dtos/operator_dto.dart';
import 'package:smart_dispatch_mobile/features/operator/data/repositories/operator_repository_impl.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/operator_status.dart';

class MockOperatorRemoteDataSource extends Mock
    implements OperatorRemoteDataSource {}

final _point = GeoPoint(latitude: 24.713552, longitude: 46.675297);

OperatorDto _dto({String status = 'available'}) => OperatorDto(
  userId: 7,
  name: 'Sam Operator',
  email: 'sam@example.com',
  status: status,
  lat: 24.713552,
  lng: 46.675297,
);

DioException _httpError(int statusCode, String code) {
  final options = RequestOptions(path: '/api/operators/me/status');
  return DioException(
    type: DioExceptionType.badResponse,
    requestOptions: options,
    response: Response(
      statusCode: statusCode,
      data: {
        'error': {'code': code, 'message': 'server message'},
      },
      requestOptions: options,
    ),
  );
}

DioException _connectionError() => DioException(
  type: DioExceptionType.connectionError,
  requestOptions: RequestOptions(path: '/api/operators/me'),
);

void main() {
  late MockOperatorRemoteDataSource remote;
  late OperatorRepositoryImpl repository;

  setUp(() {
    remote = MockOperatorRemoteDataSource();
    repository = OperatorRepositoryImpl(remote);
  });

  group('getMe', () {
    test('maps the current operator', () async {
      when(() => remote.getMe()).thenAnswer((_) async => _dto());

      final operator = await repository.getMe();

      expect(operator.id, 7);
      expect(operator.status, OperatorStatus.available);
      expect(operator.location, _point);
    });

    test('maps an on-mission operator', () async {
      when(() => remote.getMe())
          .thenAnswer((_) async => _dto(status: 'on_mission'));

      expect((await repository.getMe()).status, OperatorStatus.onMission);
    });

    test('maps a malformed status to a serialization failure', () async {
      when(() => remote.getMe())
          .thenAnswer((_) async => _dto(status: 'mystery'));

      await expectLater(
        repository.getMe(),
        throwsA(isA<SerializationFailure>()),
      );
    });

    test('maps network failures', () async {
      when(() => remote.getMe()).thenThrow(_connectionError());

      await expectLater(
        repository.getMe(),
        throwsA(isA<NoConnectionFailure>()),
      );
    });
  });

  group('setStatus', () {
    test('sends the wire status and returns the server operator', () async {
      when(() => remote.setStatus('off_duty'))
          .thenAnswer((_) async => _dto(status: 'off_duty'));

      final operator = await repository.setStatus(OperatorStatus.offDuty);

      verify(() => remote.setStatus('off_duty')).called(1);
      expect(operator.status, OperatorStatus.offDuty);
    });

    test('maps 409 OPERATOR_BUSY to a conflict with the server code', () async {
      when(() => remote.setStatus(any()))
          .thenThrow(_httpError(409, 'OPERATOR_BUSY'));

      await expectLater(
        repository.setStatus(OperatorStatus.offDuty),
        throwsA(
          isA<ConflictFailure>().having(
            (failure) => failure.serverCode,
            'serverCode',
            'OPERATOR_BUSY',
          ),
        ),
      );
    });

    test('maps other 409 codes to a generic conflict', () async {
      when(() => remote.setStatus(any()))
          .thenThrow(_httpError(409, 'STATE_CONFLICT'));

      await expectLater(
        repository.setStatus(OperatorStatus.available),
        throwsA(
          isA<ConflictFailure>().having(
            (failure) => failure.serverCode,
            'serverCode',
            'STATE_CONFLICT',
          ),
        ),
      );
    });

    test('maps 400 to a validation failure', () async {
      when(() => remote.setStatus(any()))
          .thenThrow(_httpError(400, 'INVALID_STATUS'));

      await expectLater(
        repository.setStatus(OperatorStatus.available),
        throwsA(isA<ValidationFailure>()),
      );
    });

    test('maps 401 to an unauthorized failure', () async {
      when(() => remote.setStatus(any()))
          .thenThrow(_httpError(401, 'UNAUTHORIZED'));

      await expectLater(
        repository.setStatus(OperatorStatus.available),
        throwsA(isA<UnauthorizedFailure>()),
      );
    });

    test('rejects requesting on_mission as a serialization failure', () async {
      await expectLater(
        repository.setStatus(OperatorStatus.onMission),
        throwsA(isA<SerializationFailure>()),
      );
      verifyNever(() => remote.setStatus(any()));
    });
  });

  group('sendLocation', () {
    test('sends the point coordinates', () async {
      when(
        () => remote.sendLocation(lat: _point.latitude, lng: _point.longitude),
      ).thenAnswer((_) async {});

      await repository.sendLocation(_point);

      verify(
        () => remote.sendLocation(lat: _point.latitude, lng: _point.longitude),
      ).called(1);
    });

    test('propagates failures to the caller', () async {
      when(
        () => remote.sendLocation(
          lat: any(named: 'lat'),
          lng: any(named: 'lng'),
        ),
      ).thenThrow(_connectionError());

      await expectLater(
        repository.sendLocation(_point),
        throwsA(isA<NoConnectionFailure>()),
      );
    });

    test('maps 401 to an unauthorized failure', () async {
      when(
        () => remote.sendLocation(
          lat: any(named: 'lat'),
          lng: any(named: 'lng'),
        ),
      ).thenThrow(_httpError(401, 'UNAUTHORIZED'));

      await expectLater(
        repository.sendLocation(_point),
        throwsA(isA<UnauthorizedFailure>()),
      );
    });
  });
}
