import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:smart_dispatch_mobile/features/auth/data/auth_providers.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user_role.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/auth_submit_result.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/session_controller.dart';

part 'generated/sign_up_controller.g.dart';

@riverpod
class SignUpController extends _$SignUpController {
  @override
  FutureOr<void> build() {}

  Future<AuthSubmitResult> submit({
    required String name,
    required String email,
    required String password,
    required UserRole role,
  }) async {
    if (state.isLoading) return AuthSubmitResult.failed;
    state = const AsyncLoading();
    final result = await AsyncValue.guard(() async {
      final user = await ref
          .read(authRepositoryProvider)
          .signUp(name: name, email: email, password: password, role: role);
      if (!ref.mounted) return false;
      return ref.read(sessionControllerProvider.notifier).completeSignIn(user);
    });
    if (!ref.mounted) return AuthSubmitResult.failed;
    state = result;
    if (result.hasError) return AuthSubmitResult.failed;
    return result.value == true
        ? AuthSubmitResult.signedIn
        : AuthSubmitResult.unsupportedRole;
  }
}
