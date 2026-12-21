import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/screens/citizen_home_screen.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/screens/report_incident_screen.dart';

part 'generated/citizen_routes.g.dart';

@TypedGoRoute<CitizenHomeRoute>(
  path: '/citizen',
  routes: [TypedGoRoute<ReportIncidentRoute>(path: 'report')],
)
class CitizenHomeRoute extends GoRouteData with $CitizenHomeRoute {
  const CitizenHomeRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      const CitizenHomeScreen();
}

class ReportIncidentRoute extends GoRouteData with $ReportIncidentRoute {
  const ReportIncidentRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      const ReportIncidentScreen();
}
