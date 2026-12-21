import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:smart_dispatch_mobile/core/network/api_client.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/data_sources/incident_remote_data_source.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/repositories/incident_repository_impl.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/repositories/incident_repository.dart';

part 'generated/incident_providers.g.dart';

@Riverpod(keepAlive: true)
IncidentRepository incidentRepository(Ref ref) => IncidentRepositoryImpl(
  IncidentRemoteDataSource(ref.watch(apiClientProvider)),
);
