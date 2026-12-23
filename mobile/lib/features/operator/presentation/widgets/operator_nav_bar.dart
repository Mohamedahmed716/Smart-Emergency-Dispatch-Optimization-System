import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_navigation_bar.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/routes/operator_routes.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Shared bottom navigation bar for the Operator shell (`Duty`, `History`,
/// `Settings`).
class OperatorNavBar extends StatelessWidget {
  const OperatorNavBar({super.key, required this.selectedIndex});

  final int selectedIndex;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppNavigationBar(
      selectedIndex: selectedIndex,
      items: [
        AppNavItem(
          iconAsset: 'assets/icons/nav_duty.svg',
          label: l10n.operatorDutyTitle,
        ),
        AppNavItem(
          iconAsset: 'assets/icons/nav_history.svg',
          label: l10n.navHistory,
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
            const OperatorHomeRoute().go(context);
          case 1:
            const OperatorHistoryRoute().go(context);
          case 2:
            const OperatorSettingsRoute().go(context);
        }
      },
    );
  }
}
