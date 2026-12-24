import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/error/failure_messages.dart';
import 'package:smart_dispatch_mobile/core/location/data/location_providers.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_availability.dart';
import 'package:smart_dispatch_mobile/core/map/map_tile_provider.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_connection_controller.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_connection_status.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_radii.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_banner.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_button.dart';
import 'package:smart_dispatch_mobile/core/widgets/assignment_alert.dart';
import 'package:smart_dispatch_mobile/core/widgets/incident_status_label.dart';
import 'package:smart_dispatch_mobile/core/widgets/readiness_check.dart';
import 'package:smart_dispatch_mobile/core/widgets/state_views.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/operator.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/operator_status.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/providers/active_assignment_controller.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/providers/mission_controller.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/providers/operator_duty_controller.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/providers/operator_location_sender.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/routes/operator_routes.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/widgets/operator_location_banners.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/widgets/operator_nav_bar.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Operator duty screen (`Operator duty, off` / `Operator duty, waiting`
/// in Penpot): readiness checks and a Go-on-duty button while off duty;
/// a map with a docked panel while waiting, where a new assignment shows
/// the zoom-out alert with an Open-route action.
class OperatorHomeScreen extends ConsumerStatefulWidget {
  const OperatorHomeScreen({super.key});

  static const Duration locationPeriod = Duration(milliseconds: 2500);

  @override
  ConsumerState<OperatorHomeScreen> createState() => _OperatorHomeScreenState();
}

class _OperatorHomeScreenState extends ConsumerState<OperatorHomeScreen> {
  final MapController _mapController = MapController();
  int? _fittedAssignmentId;

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final duty = ref.watch(operatorDutyControllerProvider);
    final sender = ref.watch(
      operatorLocationSenderProvider(OperatorHomeScreen.locationPeriod),
    );
    final connection = ref.watch(realtimeConnectionControllerProvider);
    final assignment = ref
        .watch(activeAssignmentControllerProvider)
        .value
        ?.assignment;
    final tileProvider = ref.watch(mapTileProviderProvider);

    if (duty.error != null && duty.value?.operator == null) {
      return _scaffold(
        ErrorView(
          failure: duty.error is Failure
              ? duty.error! as Failure
              : UnexpectedFailure(cause: duty.error),
          onRetry: () => ref.invalidate(operatorDutyControllerProvider),
        ),
      );
    }
    return duty.when(
      loading: () => _scaffold(const _LoadingDuty()),
      error: (error, _) => _scaffold(
        ErrorView(
          failure: error is Failure ? error : UnexpectedFailure(cause: error),
          onRetry: () => ref.invalidate(operatorDutyControllerProvider),
        ),
      ),
      data: (state) {
        final operator = state.operator;
        if (operator == null) return _scaffold(const _LoadingDuty());
        final blockedFailure =
            sender.blockedFailure ?? state.locationBlockedFailure;
        final banners = OperatorLocationBanners(
          showNotSending: sender.showNotSending,
          blockedFailure: blockedFailure,
          onRequestPermission: () => unawaited(_requestPermission(context)),
          onOpenAppSettings: () => unawaited(
            _openSettings(ref.read(locationRepositoryProvider).openAppSettings),
          ),
          onOpenLocationSettings: () => unawaited(
            _openSettings(
              ref.read(locationRepositoryProvider).openLocationSettings,
            ),
          ),
        );
        if (!operator.status.isOnDuty) {
          return _scaffold(
            _OffDutyContent(
              operator: operator,
              isUpdating: state.isUpdating,
              connectionStatus: connection,
              blockedFailure: blockedFailure,
              actionFailure: state.actionFailure,
              banners: banners,
              onGoOnDuty: () => unawaited(
                ref
                    .read(operatorDutyControllerProvider.notifier)
                    .setStatus(OperatorStatus.available),
              ),
            ),
          );
        }
        final point = sender.latestPoint ?? operator.location;
        _maybeFitCamera(assignment, point);
        return _scaffold(
          Stack(
            children: [
              _DutyMap(
                key: const Key('operator-duty-map'),
                mapController: _mapController,
                point: point,
                tileProvider: tileProvider,
              ),
              Positioned(
                top: AppSpacing.lg,
                left: AppSpacing.lg,
                right: AppSpacing.lg,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (blockedFailure != null || sender.showNotSending)
                      banners,
                    if (connection == RealtimeConnectionStatus.connecting) ...[
                      if (blockedFailure != null || sender.showNotSending)
                        const SizedBox(height: AppSpacing.md),
                      AppBanner(
                        variant: AppBannerVariant.reconnecting,
                        message: l10n.operatorConnectionReconnecting,
                      ),
                    ] else if (connection ==
                        RealtimeConnectionStatus.disconnected) ...[
                      if (blockedFailure != null || sender.showNotSending)
                        const SizedBox(height: AppSpacing.md),
                      AppBanner(
                        variant: AppBannerVariant.offline,
                        message: l10n.offlineBanner,
                      ),
                    ],
                  ],
                ),
              ),
              Positioned(
                left: AppSpacing.lg,
                right: AppSpacing.lg,
                bottom: AppSpacing.lg,
                child: assignment != null
                    ? AssignmentAlert(
                        key: const Key('operator-assignment-alert'),
                        title: l10n.operatorNewAssignment(
                          assignment.incident.id.toString().padLeft(4, '0'),
                        ),
                        severity: assignment.incident.severity,
                        distanceLabel: _distanceLabel(point, assignment, l10n),
                        description: assignment.incident.description,
                        reportedAt: assignment.incident.createdAt.toLocal(),
                        assignedAt: assignment.assignedAt?.toLocal(),
                        openRouteLabel: l10n.operatorOpenRoute,
                        onOpenRoute: () => unawaited(
                          const MissionRoute().push<Object?>(context),
                        ),
                      )
                    : _WaitingPanel(
                        isUpdating: state.isUpdating,
                        lastSentAt: sender.lastSentAt,
                        onMission: operator.status == OperatorStatus.onMission,
                        actionFailure: state.actionFailure,
                        onGoOffDuty: () => unawaited(
                          ref
                              .read(operatorDutyControllerProvider.notifier)
                              .setStatus(OperatorStatus.offDuty),
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _scaffold(Widget body) => Scaffold(
    key: const Key('operator-home-screen'),
    body: SafeArea(child: body),
    bottomNavigationBar: const OperatorNavBar(selectedIndex: 0),
  );

  void _maybeFitCamera(Assignment? assignment, GeoPoint? point) {
    if (assignment == null || point == null) return;
    if (_fittedAssignmentId == assignment.id) return;
    _fittedAssignmentId = assignment.id;
    final incident = assignment.incident.location;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds.fromPoints([
            LatLng(point.latitude, point.longitude),
            LatLng(incident.latitude, incident.longitude),
          ]),
          padding: const EdgeInsets.all(AppSpacing.xxxl * 2),
        ),
      );
    });
  }

  String _distanceLabel(
    GeoPoint? point,
    Assignment assignment,
    AppLocalizations l10n,
  ) {
    if (point == null) return '';
    final meters = point.distanceTo(assignment.incident.location);
    final locale = l10n.localeName;
    if (meters >= 1000) {
      final kilometers = NumberFormat('#,##0.0', locale).format(meters / 1000);
      return l10n.missionDistanceKilometers(kilometers);
    }
    final wholeMeters = NumberFormat('#,##0', locale).format(meters.round());
    return l10n.missionDistanceMeters(wholeMeters);
  }

  Future<void> _requestPermission(BuildContext context) async {
    try {
      final permission = await ref
          .read(locationRepositoryProvider)
          .requestPermission();
      if (!mounted) return;
      if (permission == LocationPermissionState.granted) {
        ref.read(operatorDutyControllerProvider.notifier).clearLocationBlock();
        ref
            .read(
              operatorLocationSenderProvider(OperatorHomeScreen.locationPeriod)
                  .notifier,
            )
            .permissionGranted();
        ref
            .read(missionControllerProvider.notifier)
            .restartLocationSubscription();
      }
    } on Failure catch (failure) {
      if (!mounted) return;
      _showFailure(failure);
    }
  }

  Future<void> _openSettings(Future<bool> Function() open) async {
    try {
      await open();
    } on Failure catch (failure) {
      if (!mounted) return;
      _showFailure(failure);
    }
  }

  void _showFailure(Failure failure) {
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(failureMessage(failure, l10n))));
  }
}

class _OffDutyContent extends StatelessWidget {
  const _OffDutyContent({
    required this.operator,
    required this.isUpdating,
    required this.connectionStatus,
    required this.blockedFailure,
    required this.actionFailure,
    required this.banners,
    required this.onGoOnDuty,
  });

  final Operator operator;
  final bool isUpdating;
  final RealtimeConnectionStatus connectionStatus;
  final Failure? blockedFailure;
  final Failure? actionFailure;
  final Widget banners;
  final VoidCallback onGoOnDuty;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final styles = context.appTextStyles;
    final (connectionLabel, connectionOk) = switch (connectionStatus) {
      RealtimeConnectionStatus.connected => (
        l10n.operatorReadinessConnected,
        true,
      ),
      RealtimeConnectionStatus.connecting => (
        l10n.operatorConnectionReconnecting,
        false,
      ),
      RealtimeConnectionStatus.disconnected => (
        l10n.operatorConnectionDisconnected,
        false,
      ),
    };
    return ListView(
      key: const Key('operator-home-content'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Container(
          key: const Key('operator-duty-card'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.operatorDutyTitle,
                style: styles.title.copyWith(color: colors.ink),
              ),
              const SizedBox(height: AppSpacing.lg),
              DutyStatusLabel(
                onDuty: false,
                label: l10n.operatorDutyStatusOffDuty,
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                l10n.operatorDutyOffHeadline,
                style: styles.heading.copyWith(color: colors.ink),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                l10n.operatorDutyOffBody,
                style: styles.body.copyWith(color: colors.ink2),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                l10n.operatorDutyBeforeYouStart,
                style: styles.label.copyWith(color: colors.ink),
              ),
              const SizedBox(height: AppSpacing.md),
              _LocationReadinessRow(blockedFailure: blockedFailure),
              const SizedBox(height: AppSpacing.sm),
              ReadinessCheck(
                key: const Key('operator-connection-status'),
                label: l10n.operatorReadinessConnection,
                statusLabel: connectionLabel,
                ok: connectionOk,
              ),
              const SizedBox(height: AppSpacing.xl),
              AppButton(
                key: const Key('operator-duty-action'),
                label: l10n.operatorGoOnDutyAction,
                loading: isUpdating,
                onPressed: onGoOnDuty,
              ),
            ],
          ),
        ),
        if (actionFailure != null) ...[
          const SizedBox(height: AppSpacing.lg),
          Text(
            actionFailure! is ConflictFailure &&
                    (actionFailure! as ConflictFailure).serverCode ==
                        'OPERATOR_BUSY'
                ? l10n.operatorBusyConflict
                : failureMessage(actionFailure!, l10n),
            key: const Key('operator-duty-error'),
            textAlign: TextAlign.center,
            style: styles.body.copyWith(color: colors.danger),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        banners,
      ],
    );
  }
}

/// Location-access readiness row: reflects a real availability check
/// (loaded when shown and again on app resume, e.g. returning from
/// system Settings), falling back to any known duty block.
class _LocationReadinessRow extends ConsumerStatefulWidget {
  const _LocationReadinessRow({required this.blockedFailure});

  final Failure? blockedFailure;

  @override
  ConsumerState<_LocationReadinessRow> createState() =>
      _LocationReadinessRowState();
}

class _LocationReadinessRowState extends ConsumerState<_LocationReadinessRow> {
  LocationAvailability? _availability;
  AppLifecycleListener? _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _load);
    unawaited(_load());
  }

  @override
  void didUpdateWidget(_LocationReadinessRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.blockedFailure != null && widget.blockedFailure == null) {
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final availability = await ref
          .read(locationRepositoryProvider)
          .checkAvailability();
      if (!mounted) return;
      setState(() => _availability = availability);
    } catch (_) {
      // Keep the last known (or optimistic) state on a failed recheck.
      if (mounted) setState(() => _availability = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final availability = _availability;
    final ok = widget.blockedFailure != null
        ? false
        : availability != null
        ? availability.serviceEnabled &&
              availability.permission == LocationPermissionState.granted
        : true;
    return ReadinessCheck(
      key: const Key('operator-location-readiness'),
      label: l10n.operatorReadinessLocation,
      statusLabel: ok
          ? l10n.operatorReadinessAllowed
          : l10n.operatorReadinessBlocked,
      ok: ok,
    );
  }
}

class _WaitingPanel extends StatelessWidget {
  const _WaitingPanel({
    required this.isUpdating,
    required this.lastSentAt,
    required this.onMission,
    required this.actionFailure,
    required this.onGoOffDuty,
  });

  final bool isUpdating;
  final DateTime? lastSentAt;
  final bool onMission;
  final Failure? actionFailure;
  final VoidCallback onGoOffDuty;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final styles = context.appTextStyles;
    final sharedLabel = switch (lastSentAt) {
      null => null,
      final at when DateTime.now().difference(at).inSeconds < 60 =>
        l10n.operatorLocationSharedSecondsAgo(
          DateTime.now().difference(at).inSeconds,
        ),
      final at => l10n.operatorLocationSharedAt(
        DateFormat.Hm(l10n.localeName).format(at.toLocal()),
      ),
    };
    return Container(
      key: const Key('operator-duty-card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: colors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              DutyStatusLabel(
                onDuty: true,
                label: onMission
                    ? l10n.operatorDutyStatusOnMission
                    : l10n.operatorDutyStatusAvailable,
              ),
              const Spacer(),
              if (sharedLabel != null)
                Text(
                  sharedLabel,
                  style: styles.meta.copyWith(color: colors.ink2),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            l10n.operatorDutyWaitingHeadline,
            style: styles.heading.copyWith(color: colors.ink),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            l10n.operatorDutyWaitingBody,
            style: styles.body.copyWith(color: colors.ink2),
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            key: const Key('operator-duty-action'),
            label: l10n.operatorGoOffDutyAction,
            variant: AppButtonVariant.secondary,
            loading: isUpdating,
            onPressed: onMission ? null : onGoOffDuty,
          ),
          if (onMission) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.operatorBusyConflict,
              key: const Key('operator-duty-error'),
              textAlign: TextAlign.center,
              style: styles.meta.copyWith(color: colors.danger),
            ),
          ] else if (actionFailure != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              failureMessage(actionFailure!, l10n),
              key: const Key('operator-duty-error'),
              textAlign: TextAlign.center,
              style: styles.meta.copyWith(color: colors.danger),
            ),
          ],
        ],
      ),
    );
  }
}

class _DutyMap extends StatelessWidget {
  const _DutyMap({
    super.key,
    required this.mapController,
    required this.point,
    required this.tileProvider,
  });

  final MapController mapController;
  final GeoPoint? point;
  final TileProvider tileProvider;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final l10n = AppLocalizations.of(context);
    final center = point;
    if (center == null) {
      return ColoredBox(
        color: colors.mapLand,
        child: const Center(child: SizedBox.shrink()),
      );
    }
    final latLng = LatLng(center.latitude, center.longitude);
    return FlutterMap(
      mapController: mapController,
      options: MapOptions(
        initialCenter: latLng,
        initialZoom: 15.5,
        backgroundColor: colors.mapLand,
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.dispatch.smart_dispatch_mobile',
          tileProvider: tileProvider,
        ),
        MarkerLayer(
          markers: [
            Marker(
              point: latLng,
              width: 32,
              height: 32,
              alignment: Alignment.center,
              child: Container(
                key: const Key('operator-duty-marker'),
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: colors.action,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(Icons.navigation, size: 18, color: colors.onAction),
              ),
            ),
          ],
        ),
        SimpleAttributionLayer.singleLink(
          text: l10n.mapAttributionOpenStreetMap,
          showFlutterMapPrefix: false,
          backgroundColor: colors.mapLand,
          foregroundColor: colors.ink2,
        ),
      ],
    );
  }
}

class _LoadingDuty extends StatelessWidget {
  const _LoadingDuty();

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return LoadingView(
      skeleton: ListView(
        key: const Key('operator-duty-loading'),
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Container(
            height: 160,
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(AppRadii.card),
              border: Border.all(color: colors.line),
            ),
          ),
        ],
      ),
    );
  }
}
