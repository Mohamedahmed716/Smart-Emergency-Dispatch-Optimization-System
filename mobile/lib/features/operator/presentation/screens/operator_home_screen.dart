import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/widgets/state_views.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/widgets/sign_out_button.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

class OperatorHomeScreen extends StatelessWidget {
  const OperatorHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      key: const Key('operator-home-screen'),
      appBar: AppBar(
        title: Text(l10n.operatorHomeTitle),
        actions: const [SignOutButton()],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: EmptyView(
            key: const Key('operator-home-empty'),
            message: l10n.operatorHomeEmpty,
          ),
        ),
      ),
    );
  }
}
