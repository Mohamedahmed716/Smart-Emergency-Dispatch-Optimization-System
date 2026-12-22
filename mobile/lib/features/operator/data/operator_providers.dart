import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:smart_dispatch_mobile/core/network/api_client.dart';
import 'package:smart_dispatch_mobile/features/operator/data/data_sources/operator_remote_data_source.dart';
import 'package:smart_dispatch_mobile/features/operator/data/data_sources/wakelock_data_source.dart';
import 'package:smart_dispatch_mobile/features/operator/data/repositories/operator_repository_impl.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/repositories/operator_repository.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/repositories/screen_wakelock.dart';

part 'generated/operator_providers.g.dart';

@Riverpod(keepAlive: true)
OperatorRepository operatorRepository(Ref ref) => OperatorRepositoryImpl(
  OperatorRemoteDataSource(ref.watch(apiClientProvider)),
);

@Riverpod(keepAlive: true)
ScreenWakelock wakelockDataSource(Ref ref) => const WakelockDataSource();
