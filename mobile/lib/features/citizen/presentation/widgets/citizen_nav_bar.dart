import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_navigation_bar.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/routes/citizen_routes.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Shared bottom navigation bar for the Citizen shell (`Home`, `Incidents`,
/// `Settings`).
class CitizenNavBar extends StatelessWidget {
  const CitizenNavBar({super.key, required this.selectedIndex});

  final int selectedIndex;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppNavigationBar(
      selectedIndex: selectedIndex,
      items: [
        AppNavItem(iconAsset: 'assets/icons/nav_home.svg', label: l10n.navHome),
        AppNavItem(
          iconAsset: 'assets/icons/nav_incidents.svg',
          label: l10n.navIncidents,
        ),
        AppNavItem(
          iconAsset: 'assets/icons/nav_settings.svg',
          label: l10n.navSettings,
        ),
      ],
      onTap: (index) {
        if (index == selectedIndex) return;
        switch (index) {
          case 0:
            const CitizenHomeRoute().go(context);
          case 1:
            const MyIncidentsRoute().go(context);
          case 2:
            const CitizenSettingsRoute().go(context);
        }
      },
    );
  }
}
