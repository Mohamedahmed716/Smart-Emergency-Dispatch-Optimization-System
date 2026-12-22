import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:smart_dispatch_mobile/core/network/api_client.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_client_provider.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/data_sources/incident_realtime_data_source.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/data_sources/incident_remote_data_source.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/repositories/incident_repository_impl.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/repositories/incident_repository.dart';

part 'generated/incident_providers.g.dart';

@Riverpod(keepAlive: true)
IncidentRepository incidentRepository(Ref ref) => IncidentRepositoryImpl(
  IncidentRemoteDataSource(ref.watch(apiClientProvider)),
  ref.watch(incidentRealtimeDataSourceProvider),
);

@Riverpod(keepAlive: true)
IncidentRealtimeDataSource incidentRealtimeDataSource(Ref ref) =>
    IncidentRealtimeDataSource(ref.watch(realtimeClientProvider));
