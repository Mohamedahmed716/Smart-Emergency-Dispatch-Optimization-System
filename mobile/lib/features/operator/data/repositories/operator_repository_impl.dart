import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/error/guard_request.dart';
import 'package:smart_dispatch_mobile/features/operator/data/data_sources/operator_remote_data_source.dart';
import 'package:smart_dispatch_mobile/features/operator/data/dtos/operator_status_parser.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/operator.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/operator_status.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/repositories/operator_repository.dart';

final class OperatorRepositoryImpl implements OperatorRepository {
  const OperatorRepositoryImpl(this._remote);

  final OperatorRemoteDataSource _remote;

  @override
  Future<Operator> getMe() => guardRequest(() async {
    final dto = await _remote.getMe();
    return dto.toEntity();
  });

  @override
  Future<Operator> setStatus(OperatorStatus status) => guardRequest(() async {
    final dto = await _remote.setStatus(operatorStatusToWire(status));
    return dto.toEntity();
  });

  @override
  Future<void> sendLocation(GeoPoint point) => guardRequest(
    () => _remote.sendLocation(lat: point.latitude, lng: point.longitude),
  );
}
