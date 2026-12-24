import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/screens/sign_in_screen.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/screens/sign_up_screen.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/screens/splash_screen.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/screens/unsupported_role_screen.dart';

part 'generated/auth_routes.g.dart';

@TypedGoRoute<SplashRoute>(path: '/splash')
class SplashRoute extends GoRouteData with $SplashRoute {
  const SplashRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      const SplashScreen();
}

@TypedGoRoute<SignInRoute>(path: '/sign-in')
class SignInRoute extends GoRouteData with $SignInRoute {
  const SignInRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      const SignInScreen();
}

@TypedGoRoute<SignUpRoute>(path: '/sign-up')
class SignUpRoute extends GoRouteData with $SignUpRoute {
  const SignUpRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      const SignUpScreen();
}

@TypedGoRoute<UnsupportedRoleRoute>(path: '/unsupported-role')
class UnsupportedRoleRoute extends GoRouteData with $UnsupportedRoleRoute {
  const UnsupportedRoleRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      const UnsupportedRoleScreen();
}
