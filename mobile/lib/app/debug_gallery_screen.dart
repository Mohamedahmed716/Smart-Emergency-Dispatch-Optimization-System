import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/app/theme.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';
import 'package:smart_dispatch_mobile/core/widgets/account_row.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_banner.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_button.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_dialog.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_navigation_bar.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_text_field.dart';
import 'package:smart_dispatch_mobile/core/widgets/assignment_alert.dart';
import 'package:smart_dispatch_mobile/core/widgets/filter_control.dart';
import 'package:smart_dispatch_mobile/core/widgets/incident_card.dart';
import 'package:smart_dispatch_mobile/core/widgets/language_switch.dart';
import 'package:smart_dispatch_mobile/core/widgets/location_picker.dart';
import 'package:smart_dispatch_mobile/core/widgets/readiness_check.dart';
import 'package:smart_dispatch_mobile/core/widgets/response_line.dart';
import 'package:smart_dispatch_mobile/core/widgets/role_choice.dart';
import 'package:smart_dispatch_mobile/core/widgets/severity_indicator.dart';
import 'package:smart_dispatch_mobile/core/widgets/severity_selector.dart';
import 'package:smart_dispatch_mobile/core/widgets/slide_to_confirm.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_segmented_control.dart';
import 'package:smart_dispatch_mobile/core/widgets/incident_status_label.dart';
import 'package:smart_dispatch_mobile/core/widgets/state_views.dart';

/// Debug-only catalogue of the shared design-system widgets, rendered in
/// light and dark. Registered only in debug builds (`/dev/gallery`).
class DebugGalleryScreen extends StatefulWidget {
  const DebugGalleryScreen({super.key, this.tileProvider});

  final TileProvider? tileProvider;

  @override
  State<DebugGalleryScreen> createState() => _DebugGalleryScreenState();
}

class _DebugGalleryScreenState extends State<DebugGalleryScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _descriptionController = TextEditingController(
    text: 'Smoke is coming from a shop on the ground floor.',
  );

  Severity? _severity;
  String _filter = 'All';
  String _role = 'Citizen';
  Locale _locale = const Locale('en');
  int _navIndex = 0;
  int _slideCount = 0;
  GeoPoint _pin = GeoPoint(latitude: 31.2001, longitude: 29.9187);

  static final GeoPoint _gps = GeoPoint(latitude: 31.2001, longitude: 29.9187);

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('debug-gallery-screen'),
      appBar: AppBar(title: const Text('Design system gallery')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          for (final brightness in Brightness.values) ...[
            _ThemedSection(
              brightness: brightness,
              child: _GalleryContent(
                tileProvider: widget.tileProvider ?? NetworkTileProvider(),
                emailController: _emailController,
                passwordController: _passwordController,
                descriptionController: _descriptionController,
                severity: _severity,
                onSeverityChanged: (value) => setState(() => _severity = value),
                filter: _filter,
                onFilterChanged: (value) => setState(() => _filter = value),
                role: _role,
                onRoleChanged: (value) => setState(() => _role = value),
                locale: _locale,
                onLocaleChanged: (value) => setState(() => _locale = value),
                navIndex: _navIndex,
                onNavChanged: (value) => setState(() => _navIndex = value),
                slideCount: _slideCount,
                onSlideConfirmed: () => setState(() => _slideCount += 1),
                pin: _pin,
                onPinMoved: (point) => setState(() => _pin = point),
                gps: _gps,
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),
          ],
        ],
      ),
    );
  }
}

class _ThemedSection extends StatelessWidget {
  const _ThemedSection({required this.brightness, required this.child});

  final Brightness brightness;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: brightness == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
      child: Builder(
        builder: (context) => Container(
          decoration: BoxDecoration(
            color: context.appColors.bg,
            border: Border.all(color: context.appColors.line),
          ),
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                brightness.name,
                style: context.appTextStyles.title.copyWith(
                  color: context.appColors.ink,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class _GalleryContent extends StatelessWidget {
  const _GalleryContent({
    required this.tileProvider,
    required this.emailController,
    required this.passwordController,
    required this.descriptionController,
    required this.severity,
    required this.onSeverityChanged,
    required this.filter,
    required this.onFilterChanged,
    required this.role,
    required this.onRoleChanged,
    required this.locale,
    required this.onLocaleChanged,
    required this.navIndex,
    required this.onNavChanged,
    required this.slideCount,
    required this.onSlideConfirmed,
    required this.pin,
    required this.onPinMoved,
    required this.gps,
  });

  final TileProvider tileProvider;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final TextEditingController descriptionController;
  final Severity? severity;
  final ValueChanged<Severity> onSeverityChanged;
  final String filter;
  final ValueChanged<String> onFilterChanged;
  final String role;
  final ValueChanged<String> onRoleChanged;
  final Locale locale;
  final ValueChanged<Locale> onLocaleChanged;
  final int navIndex;
  final ValueChanged<int> onNavChanged;
  final int slideCount;
  final VoidCallback onSlideConfirmed;
  final GeoPoint pin;
  final ValueChanged<GeoPoint> onPinMoved;
  final GeoPoint gps;

  static final DateTime _reported = DateTime(2026, 12, 23, 12, 41);
  static final DateTime _assigned = DateTime(2026, 12, 23, 12, 41);

  @override
  Widget build(BuildContext context) {
    final gap = const SizedBox(height: AppSpacing.lg);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppButton(label: 'Send report', onPressed: () {}),
        gap,
        AppButton(
          label: 'Go off duty',
          variant: AppButtonVariant.secondary,
          onPressed: () {},
        ),
        gap,
        AppButton(
          label: 'Sign out',
          variant: AppButtonVariant.destructive,
          onPressed: () {},
        ),
        gap,
        const AppButton(label: 'Sending…', onPressed: null, loading: true),
        gap,
        const AppButton(label: 'Disabled', onPressed: null),
        gap,
        AppTextField(
          label: 'Email',
          hint: 'name@example.com',
          controller: emailController,
          keyboardType: TextInputType.emailAddress,
        ),
        gap,
        AppPasswordField(label: 'Password', controller: passwordController),
        gap,
        AppDescriptionField(
          label: 'What is happening?',
          hint: 'For example, smoke from a ground floor shop',
          controller: descriptionController,
        ),
        gap,
        const AppBanner(
          variant: AppBannerVariant.offline,
          message: 'You are offline',
        ),
        gap,
        const AppBanner(
          variant: AppBannerVariant.weakGps,
          message: 'Weak GPS. Check the pin.',
        ),
        gap,
        const AppBanner(
          variant: AppBannerVariant.sendFailed,
          message: 'Report not sent. Try again.',
        ),
        gap,
        const AppBanner(
          variant: AppBannerVariant.sessionExpired,
          message: 'Session expired. Sign in again.',
        ),
        gap,
        const AppBanner(
          variant: AppBannerVariant.reconnecting,
          message: 'Reconnecting…',
        ),
        gap,
        Wrap(
          spacing: AppSpacing.xl,
          runSpacing: AppSpacing.lg,
          children: [
            for (var level = 1; level <= 5; level++)
              SeverityIndicator(severity: Severity(level)),
          ],
        ),
        gap,
        SeveritySelector(value: severity, onChanged: onSeverityChanged),
        gap,
        ResponseLine(reportedAt: _reported, assignedAt: _assigned),
        gap,
        IncidentCard(
          referenceLabel: '#0412',
          severity: Severity(4),
          description: 'Smoke from a shop on the ground floor.',
          reportedAt: _reported,
          assignedAt: _assigned,
          onTap: () {},
        ),
        gap,
        const IncidentCardResolved(
          description: 'Car accident near the bridge',
          resolvedLabel: 'Resolved',
          severityAndTimeLabel: 'Severe · Yesterday, 21:40',
        ),
        gap,
        const RecentRow(
          description: 'Broken traffic light',
          relativeLabel: '18 min ago',
          statusKind: IncidentStatusKind.waiting,
          statusLabel: 'Waiting for a unit',
        ),
        gap,
        FilterControl<String>(
          options: const [
            SegmentOption(value: 'All', label: 'All'),
            SegmentOption(value: 'Open', label: 'Open'),
            SegmentOption(value: 'Resolved', label: 'Resolved'),
          ],
          selected: filter,
          onChanged: onFilterChanged,
        ),
        gap,
        RoleChoice<String>(
          options: const [
            RoleOption(
              value: 'Citizen',
              label: 'Citizen',
              description: 'Report emergencies',
              iconAsset: 'assets/icons/role_citizen.svg',
            ),
            RoleOption(
              value: 'Operator',
              label: 'Operator',
              description: 'Respond on duty',
              iconAsset: 'assets/icons/role_operator.svg',
            ),
          ],
          selected: role,
          onChanged: onRoleChanged,
        ),
        gap,
        LanguageSwitch(locale: locale, onChanged: onLocaleChanged),
        gap,
        const AccountRow(
          name: 'Mariam Hassan',
          email: 'mariam@example.com',
          roleLabel: 'Citizen',
        ),
        gap,
        const ReadinessCheck(
          label: 'Location access',
          statusLabel: 'Allowed',
          ok: true,
        ),
        gap,
        const ReadinessCheck(
          label: 'Connection to dispatch',
          statusLabel: 'Connected',
          ok: true,
        ),
        gap,
        const Row(
          children: [
            DutyStatusLabel(onDuty: true, label: 'On duty'),
            SizedBox(width: AppSpacing.xl),
            DutyStatusLabel(onDuty: false, label: 'Off duty'),
          ],
        ),
        gap,
        SlideToConfirm(
          label: 'Slide to confirm arrival',
          onConfirmed: onSlideConfirmed,
        ),
        if (slideCount > 0) ...[
          const SizedBox(height: AppSpacing.sm),
          Text('Confirmed $slideCount time(s)'),
        ],
        gap,
        AssignmentAlert(
          title: 'New assignment #0412',
          severity: Severity(4),
          distanceLabel: '0.8 km',
          description: 'Smoke from a shop on the ground floor.',
          openRouteLabel: 'Open route',
          onOpenRoute: () {},
          reportedAt: _reported,
          assignedAt: _assigned,
        ),
        gap,
        EmptyState(
          title: 'No incidents yet',
          message: 'Reports you send will show here.',
          actionLabel: 'Report an incident',
          onAction: () {},
        ),
        gap,
        ErrorView(
          failure: UnexpectedFailure(cause: 'gallery'),
          onRetry: () {},
        ),
        gap,
        LocationPicker(
          gpsPoint: gps,
          pinPoint: pin,
          accuracyMeters: 12,
          onPinMoved: onPinMoved,
          tileProvider: tileProvider,
          hintLabel: 'Drag the pin to adjust',
          accuracyLabel: 'GPS accurate to about 12 m',
          attributionLabel: '© OpenStreetMap contributors',
        ),
        gap,
        AppButton(
          label: 'Show confirmation dialog',
          variant: AppButtonVariant.secondary,
          onPressed: () => showAppConfirmDialog(
            context,
            title: 'Sign out while on duty?',
            message: 'You will stop receiving assignments.',
            confirmLabel: 'Go off duty and sign out',
            cancelLabel: 'Stay signed in',
            destructive: true,
          ),
        ),
        gap,
        AppNavigationBar(
          items: const [
            AppNavItem(iconAsset: 'assets/icons/nav_home.svg', label: 'Home'),
            AppNavItem(
              iconAsset: 'assets/icons/nav_incidents.svg',
              label: 'Incidents',
            ),
            AppNavItem(
              iconAsset: 'assets/icons/nav_settings.svg',
              label: 'Settings',
            ),
          ],
          selectedIndex: navIndex,
          onTap: onNavChanged,
        ),
      ],
    );
  }
}
