import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/screens/mission_screen.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/screens/operator_home_screen.dart';

part 'generated/operator_routes.g.dart';

@TypedGoRoute<OperatorHomeRoute>(
  path: '/operator',
  routes: [TypedGoRoute<MissionRoute>(path: 'mission')],
)
class OperatorHomeRoute extends GoRouteData with $OperatorHomeRoute {
  const OperatorHomeRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      const OperatorHomeScreen();
}

class MissionRoute extends GoRouteData with $MissionRoute {
  const MissionRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      const MissionScreen();
}
