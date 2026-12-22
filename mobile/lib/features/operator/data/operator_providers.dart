import 'package:dio/dio.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:smart_dispatch_mobile/core/config/app_config.dart';
import 'package:smart_dispatch_mobile/core/network/api_client.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_client_provider.dart';
import 'package:smart_dispatch_mobile/features/operator/data/data_sources/assignment_realtime_data_source.dart';
import 'package:smart_dispatch_mobile/features/operator/data/data_sources/assignment_remote_data_source.dart';
import 'package:smart_dispatch_mobile/features/operator/data/data_sources/open_route_service_data_source.dart';
import 'package:smart_dispatch_mobile/features/operator/data/data_sources/operator_remote_data_source.dart';
import 'package:smart_dispatch_mobile/features/operator/data/data_sources/wakelock_data_source.dart';
import 'package:smart_dispatch_mobile/features/operator/data/repositories/assignment_repository_impl.dart';
import 'package:smart_dispatch_mobile/features/operator/data/repositories/operator_repository_impl.dart';
import 'package:smart_dispatch_mobile/features/operator/data/repositories/routing_repository_impl.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/repositories/assignment_repository.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/repositories/operator_repository.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/repositories/routing_repository.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/repositories/screen_wakelock.dart';

part 'generated/operator_providers.g.dart';

@Riverpod(keepAlive: true)
OperatorRepository operatorRepository(Ref ref) => OperatorRepositoryImpl(
  OperatorRemoteDataSource(ref.watch(apiClientProvider)),
);

@Riverpod(keepAlive: true)
ScreenWakelock wakelockDataSource(Ref ref) => const WakelockDataSource();

@Riverpod(keepAlive: true)
AssignmentRepository assignmentRepository(Ref ref) => AssignmentRepositoryImpl(
  AssignmentRemoteDataSource(ref.watch(apiClientProvider)),
  ref.watch(assignmentRealtimeDataSourceProvider),
);

@Riverpod(keepAlive: true)
AssignmentRealtimeDataSource assignmentRealtimeDataSource(Ref ref) =>
    AssignmentRealtimeDataSource(ref.watch(realtimeClientProvider));

/// Dio for OpenRouteService only. Deliberately separate from
/// `apiClientProvider`: no backend base URL, no auth interceptor, no
/// token store, and no logging interceptor, so the backend token can
/// never reach ORS and the ORS key is only ever sent to ORS.
@Riverpod(keepAlive: true)
Dio routingClient(Ref ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://api.heigit.org/openrouteservice',
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
    ),
  );
  ref.onDispose(dio.close);
  return dio;
}

@Riverpod(keepAlive: true)
RoutingRepository routingRepository(Ref ref) {
  final config = ref.watch(appConfigProvider);
  return RoutingRepositoryImpl(
    OpenRouteServiceDataSource(
      ref.watch(routingClientProvider),
      config.orsApiKey,
    ),
    hasKey: config.hasRoutingKey,
  );
}
