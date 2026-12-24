import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/screens/settings_screen.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/screens/citizen_home_screen.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/screens/incident_detail_screen.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/screens/my_incidents_screen.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/screens/report_incident_screen.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/widgets/citizen_nav_bar.dart';

part 'generated/citizen_routes.g.dart';

@TypedGoRoute<CitizenHomeRoute>(
  path: '/citizen',
  routes: [
    TypedGoRoute<ReportIncidentRoute>(path: 'report'),
    TypedGoRoute<MyIncidentsRoute>(path: 'incidents'),
    TypedGoRoute<IncidentDetailRoute>(path: 'incidents/:id'),
    TypedGoRoute<CitizenSettingsRoute>(path: 'settings'),
  ],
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

class MyIncidentsRoute extends GoRouteData with $MyIncidentsRoute {
  const MyIncidentsRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      const MyIncidentsScreen();
}

class IncidentDetailRoute extends GoRouteData with $IncidentDetailRoute {
  const IncidentDetailRoute({required this.id});

  final int id;

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      IncidentDetailScreen(id: id);
}

class CitizenSettingsRoute extends GoRouteData with $CitizenSettingsRoute {
  const CitizenSettingsRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      const SettingsScreen(
        bottomNavigationBar: CitizenNavBar(selectedIndex: 2),
      );
}
