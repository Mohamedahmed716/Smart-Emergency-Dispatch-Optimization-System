import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/data_sources/incident_remote_data_source.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/dtos/incident_dto.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/dtos/incident_page_dto.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/repositories/incident_repository_impl.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident_status.dart';

class MockIncidentRemoteDataSource extends Mock
    implements IncidentRemoteDataSource {}

final _location = GeoPoint(latitude: 24.713552, longitude: 46.675297);

IncidentDto _dto({
  int id = 12,
  String status = 'pending',
  double lat = 24.713552,
  double lng = 46.675297,
}) => IncidentDto(
  id: id,
  lat: lat,
  lng: lng,
  severity: 4,
  description: 'Car crash',
  status: status,
  createdAt: DateTime.utc(2026, 12, 21, 10, 15, 30),
);

DioException _httpError(
  int statusCode,
  String code, {
  String path = '/api/incidents',
}) {
  final options = RequestOptions(path: path);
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

void main() {
  late MockIncidentRemoteDataSource remote;
  late IncidentRepositoryImpl repository;

  setUpAll(() {
    registerFallbackValue(_location);
    registerFallbackValue(Severity(1));
  });

  setUp(() {
    remote = MockIncidentRemoteDataSource();
    repository = IncidentRepositoryImpl(remote);
  });

  group('report', () {
    test(
      'sends the location, severity and description and maps the result',
      () async {
        when(
          () => remote.report(
            lat: 24.713552,
            lng: 46.675297,
            severity: 4,
            description: 'Car crash',
          ),
        ).thenAnswer((_) async => _dto());

        final incident = await repository.report(
          location: _location,
          severity: Severity(4),
          description: 'Car crash',
        );

        expect(incident.id, 12);
        expect(incident.location, _location);
        expect(incident.severity, Severity(4));
        expect(incident.description, 'Car crash');
        expect(incident.status, IncidentStatus.pending);
        expect(
          incident.createdAt,
          DateTime.utc(2026, 12, 21, 10, 15, 30).toLocal(),
        );
        verify(
          () => remote.report(
            lat: 24.713552,
            lng: 46.675297,
            severity: 4,
            description: 'Car crash',
          ),
        ).called(1);
      },
    );

    test('maps HTTP failures from the server', () async {
      final cases = <({int status, String code, Matcher failure})>[
        (
          status: 400,
          code: 'VALIDATION_ERROR',
          failure: isA<ValidationFailure>(),
        ),
        (
          status: 401,
          code: 'INVALID_TOKEN',
          failure: isA<UnauthorizedFailure>(),
        ),
        (status: 403, code: 'FORBIDDEN', failure: isA<ForbiddenFailure>()),
        (status: 409, code: 'CONFLICT', failure: isA<ConflictFailure>()),
        (status: 429, code: 'RATE_LIMITED', failure: isA<RateLimitFailure>()),
        (status: 500, code: 'INTERNAL', failure: isA<ServerFailure>()),
      ];
      for (final testCase in cases) {
        when(
          () => remote.report(
            lat: any(named: 'lat'),
            lng: any(named: 'lng'),
            severity: any(named: 'severity'),
            description: any(named: 'description'),
          ),
        ).thenAnswer(
          (_) async => throw _httpError(testCase.status, testCase.code),
        );

        await expectLater(
          repository.report(
            location: _location,
            severity: Severity(4),
            description: 'Car crash',
          ),
          throwsA(testCase.failure),
          reason: 'status ${testCase.status}',
        );
      }
    });

    test('maps transport failures', () async {
      for (final type in [
        DioExceptionType.connectionTimeout,
        DioExceptionType.receiveTimeout,
        DioExceptionType.sendTimeout,
      ]) {
        when(
          () => remote.report(
            lat: any(named: 'lat'),
            lng: any(named: 'lng'),
            severity: any(named: 'severity'),
            description: any(named: 'description'),
          ),
        ).thenAnswer(
          (_) async => throw DioException(
            requestOptions: RequestOptions(path: '/api/incidents'),
            type: type,
          ),
        );

        await expectLater(
          repository.report(
            location: _location,
            severity: Severity(4),
            description: 'Car crash',
          ),
          throwsA(isA<TimeoutFailure>()),
          reason: '$type',
        );
      }

      when(
        () => remote.report(
          lat: any(named: 'lat'),
          lng: any(named: 'lng'),
          severity: any(named: 'severity'),
          description: any(named: 'description'),
        ),
      ).thenAnswer(
        (_) async => throw DioException(
          requestOptions: RequestOptions(path: '/api/incidents'),
          type: DioExceptionType.connectionError,
        ),
      );

      await expectLater(
        repository.report(
          location: _location,
          severity: Severity(4),
          description: 'Car crash',
        ),
        throwsA(isA<NoConnectionFailure>()),
      );
    });

    test('maps malformed responses to a serialization failure', () async {
      when(
        () => remote.report(
          lat: any(named: 'lat'),
          lng: any(named: 'lng'),
          severity: any(named: 'severity'),
          description: any(named: 'description'),
        ),
      ).thenAnswer((_) async => _dto(status: 'unknown'));

      await expectLater(
        repository.report(
          location: _location,
          severity: Severity(4),
          description: 'Car crash',
        ),
        throwsA(isA<SerializationFailure>()),
      );

      when(
        () => remote.report(
          lat: any(named: 'lat'),
          lng: any(named: 'lng'),
          severity: any(named: 'severity'),
          description: any(named: 'description'),
        ),
      ).thenAnswer((_) async => _dto(lat: 91));

      await expectLater(
        repository.report(
          location: _location,
          severity: Severity(4),
          description: 'Car crash',
        ),
        throwsA(isA<SerializationFailure>()),
      );

      when(
        () => remote.report(
          lat: any(named: 'lat'),
          lng: any(named: 'lng'),
          severity: any(named: 'severity'),
          description: any(named: 'description'),
        ),
      ).thenAnswer((_) async => throw const FormatException('empty body'));

      await expectLater(
        repository.report(
          location: _location,
          severity: Severity(4),
          description: 'Car crash',
        ),
        throwsA(isA<SerializationFailure>()),
      );
    });
  });

  group('getMine', () {
    test('forwards paging and maps every incident', () async {
      when(() => remote.getMine(page: 2, limit: 5)).thenAnswer(
        (_) async => IncidentPageDto(
          items: [
            _dto(id: 12),
            _dto(id: 9, status: 'assigned'),
          ],
          page: 2,
          limit: 5,
          total: 6,
        ),
      );

      final page = await repository.getMine(page: 2, limit: 5);

      expect(page.page, 2);
      expect(page.limit, 5);
      expect(page.total, 6);
      expect(page.items.map((incident) => incident.id), [12, 9]);
      expect(page.items.last.status, IncidentStatus.assigned);
    });

    test('uses the default page and limit', () async {
      when(() => remote.getMine(page: 1, limit: 20)).thenAnswer(
        (_) async =>
            const IncidentPageDto(items: [], page: 1, limit: 20, total: 0),
      );

      final page = await repository.getMine();

      expect(page.items, isEmpty);
      verify(() => remote.getMine(page: 1, limit: 20)).called(1);
    });

    test('maps malformed responses to a serialization failure', () async {
      when(() => remote.getMine(page: 1, limit: 5)).thenAnswer(
        (_) async => IncidentPageDto(
          items: [_dto(status: 'unknown')],
          page: 1,
          limit: 5,
          total: 1,
        ),
      );

      await expectLater(
        repository.getMine(page: 1, limit: 5),
        throwsA(isA<SerializationFailure>()),
      );
    });

    test('maps server failures', () async {
      when(() => remote.getMine(page: 1, limit: 5)).thenAnswer(
        (_) async =>
            throw _httpError(500, 'INTERNAL', path: '/api/incidents/mine'),
      );

      await expectLater(
        repository.getMine(page: 1, limit: 5),
        throwsA(isA<ServerFailure>()),
      );
    });
  });
}
