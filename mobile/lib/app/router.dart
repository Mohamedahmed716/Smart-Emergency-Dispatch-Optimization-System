import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:smart_dispatch_mobile/app/debug_gallery_screen.dart';
import 'package:smart_dispatch_mobile/app/redirect.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/session_controller.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/routes/auth_routes.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/routes/citizen_routes.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/routes/operator_routes.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

part 'generated/router.g.dart';

final class RouterRefresh extends ChangeNotifier {
  void refresh() => notifyListeners();
}

@riverpod
GoRouter appRouter(Ref ref) {
  final refresh = RouterRefresh();
  ref.listen(sessionControllerProvider, (_, _) => refresh.refresh());
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) => resolveRedirect(
      ref.read(sessionControllerProvider),
      state.matchedLocation,
    ),
    routes: [
      $splashRoute,
      $signInRoute,
      $signUpRoute,
      $unsupportedRoleRoute,
      $citizenHomeRoute,
      $operatorHomeRoute,
      if (kDebugMode)
        GoRoute(
          path: '/dev/gallery',
          builder: (context, state) => const DebugGalleryScreen(),
        ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(child: Text(AppLocalizations.of(context).notFoundFailure)),
    ),
  );
}
