import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:smart_dispatch_mobile/core/network/api_client.dart';
import 'package:smart_dispatch_mobile/core/storage/token_store.dart';
import 'package:smart_dispatch_mobile/features/auth/data/data_sources/auth_remote_data_source.dart';
import 'package:smart_dispatch_mobile/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/repositories/auth_repository.dart';

part 'generated/auth_providers.g.dart';

@Riverpod(keepAlive: true)
AuthRepository authRepository(Ref ref) => AuthRepositoryImpl(
  AuthRemoteDataSource(ref.watch(apiClientProvider)),
  ref.watch(tokenStoreProvider),
);
