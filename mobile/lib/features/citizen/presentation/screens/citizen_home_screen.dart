import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/widgets/state_views.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/widgets/sign_out_button.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/routes/citizen_routes.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

class CitizenHomeScreen extends StatelessWidget {
  const CitizenHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      key: const Key('citizen-home-screen'),
      appBar: AppBar(
        title: Text(l10n.citizenHomeTitle),
        actions: const [SignOutButton()],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              EmptyView(
                key: const Key('citizen-home-empty'),
                message: l10n.citizenHomeEmpty,
              ),
              const SizedBox(height: AppSpacing.lg),
              SizedBox(
                height: AppSpacing.touchTarget,
                child: FilledButton.icon(
                  key: const Key('citizen-report-button'),
                  onPressed: () => const ReportIncidentRoute().go(context),
                  icon: const Icon(Icons.add_alert_outlined),
                  label: Text(l10n.reportIncidentAction),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
