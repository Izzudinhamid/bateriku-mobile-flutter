import 'package:material_ui/material_ui.dart';

import '../app/state/confirmed_session.dart';
import '../design_system/theme/bateriku_theme.dart';
import '../design_system/tokens/bateriku_tokens.dart';
import '../design_system/widgets/bateriku_button.dart';
import '../features/onboarding/onboarding_location_flow.dart';
import '../features/onboarding/screens/onboarding_location_screens.dart';
import '../features/onboarding/screens/onboarding_signed_in_screen.dart';
import '../features/onboarding/state/onboarding_permission_controller.dart';
import 'onboarding_permission_fixture.dart';

/// Internal deterministic OS-result controls. The actual location screens and
/// controller live in the feature, and no native permission API is called.
class OnboardingPermissionPreview extends StatefulWidget {
  const OnboardingPermissionPreview({
    super.key,
    required this.scenario,
    this.session,
    this.title,
    this.onJourneyCompleted,
  });

  final PermissionPreviewScenario scenario;
  final ConfirmedSession? session;
  final String? title;

  /// The integrated fixture host receives only an explicitly selected place
  /// after the customer completes this optional review.
  final ValueChanged<OnboardingManualLocation?>? onJourneyCompleted;

  @override
  State<OnboardingPermissionPreview> createState() =>
      _OnboardingPermissionPreviewState();
}

class _OnboardingPermissionPreviewState
    extends State<OnboardingPermissionPreview> {
  late final _fixture = OnboardingPermissionFixture(widget.scenario);
  late final _session = widget.session ?? ConfirmedSession();
  late final _controller = OnboardingPermissionController(
    session: _session,
    read: _fixture.read,
    request: _fixture.request,
    lookup: _fixture.lookup,
  );
  OnboardingManualLocation? _manualLocation;
  String? _returnResult;
  bool _routeOpen = false;
  bool _continued = false;

  bool get _notificationOnly =>
      widget.scenario == PermissionPreviewScenario.notificationGranted ||
      widget.scenario == PermissionPreviewScenario.notificationDenied;

  @override
  void initState() {
    super.initState();
    _session.addListener(_clearPriorSession);
  }

  void _clearPriorSession() => setState(() {
    _manualLocation = null;
    _returnResult = null;
    _continued = false;
  });

  static OnboardingLocationRecoveryCopy _copy(
    OnboardingLocationStatus location,
  ) {
    if (location.access.status == OnboardingPermissionStatus.granted &&
        location.availability == OnboardingLocationAvailability.unavailable) {
      return (
        title: 'Location unavailable',
        message: 'Location lookup is unavailable in this fixture. Choose a service location manually.',
      );
    }
    return switch (location.access.status) {
      OnboardingPermissionStatus.restricted => (
        title: 'Location access is restricted',
        message: 'Choose a service location manually.',
      ),
      OnboardingPermissionStatus.unavailable => (
        title: 'Location unavailable',
        message: 'Choose a service location manually.',
      ),
      _ => (
        title: 'Location access is off',
        message: location.access.canOpenSettings
            ? 'Choose a service location manually or change your location access in Settings.'
            : 'Choose a service location manually.',
      ),
    };
  }

  Future<OnboardingSettingsExit> _settings(BuildContext context) async {
    _fixture.settingsVisits++;
    final route = MaterialPageRoute<OnboardingSettingsExit>(
      builder: (settingsContext) => OnboardingLocationSettingsScreen(
        onBack: () =>
            Navigator.of(settingsContext).pop(OnboardingSettingsExit.returned),
        onAllow: () {
          if (ModalRoute.of(settingsContext)?.isCurrent != true) return;
          _fixture.simulateSettingsAllow();
          Navigator.of(settingsContext).pop(OnboardingSettingsExit.returned);
        },
        onManual: () =>
            Navigator.of(settingsContext)
                .pop(OnboardingSettingsExit.chooseManually),
      ),
    );
    final result = await Navigator.of(context).push(route);
    await route.completed;
    return result ?? OnboardingSettingsExit.returned;
  }

  Future<void> _openLocation({bool lookupFailure = false}) async {
    if (_routeOpen || _controller.isBusy) return;
    if (widget.scenario == PermissionPreviewScenario.locationUnavailable) {
      if (lookupFailure) {
        _fixture.simulateLookupFailure();
      } else {
        _fixture.simulateUnavailablePermission();
      }
    }
    setState(() => _routeOpen = true);
    final version = _session.version;
    final route = MaterialPageRoute<OnboardingLocationOutcome>(
      builder: (_) => OnboardingLocationFlow(
        controller: _controller,
        locations: const [OnboardingPermissionFixture.sampleLocation],
        initialLocationId: OnboardingPermissionFixture.sampleLocation.id,
        recoveryCopy: _copy,
        openSettings: _settings,
      ),
    );
    final result = await Navigator.of(context).push(route);
    await route.completed;
    if (!mounted) return;
    setState(() {
      _routeOpen = false;
      if (_session.version != version || result == null) {
        _returnResult =
            'Location flow cancelled · originating context retained';
      } else {
        if (result.manualLocation != null) {
          _manualLocation = result.manualLocation;
        }
        _returnResult = result.manualLocation != null
            ? 'Manual service location confirmed'
            : 'Location permission acknowledged';
      }
    });
  }

  Future<void> _chooseManual() async {
    if (_routeOpen || _controller.isBusy) return;
    setState(() => _routeOpen = true);
    final version = _session.version;
    final route = MaterialPageRoute<OnboardingManualLocation>(
      builder: (_) => OnboardingManualLocationScreen(
        locations: const [OnboardingPermissionFixture.sampleLocation],
        initialLocationId:
            _manualLocation?.id ??
            OnboardingPermissionFixture.sampleLocation.id,
      ),
    );
    final selected = await Navigator.of(context).push(route);
    await route.completed;
    if (!mounted) return;
    setState(() {
      _routeOpen = false;
      if (_session.version == version && selected != null) {
        _manualLocation = selected;
        _returnResult = 'Manual service location confirmed';
      } else {
        _returnResult =
            'Manual selection cancelled · originating context retained';
      }
    });
  }

  Future<void> _checkNotifications() async {
    if (_routeOpen || _controller.isBusy) return;
    final accepted = await _controller.resolve(
      OnboardingPermissionKind.notifications,
    );
    if (mounted && accepted) {
      setState(() => _returnResult = 'Notification result acknowledged');
    }
  }

  Future<void> _continue() async {
    if (_routeOpen || _controller.isBusy) return;
    final version = _session.version;
    setState(() {
      _routeOpen = true;
      _continued = true;
    });
    final route = MaterialPageRoute<void>(
      builder: (context) => OnboardingSignedInScreen(
        onContinue: () => Navigator.of(context).pop(),
      ),
    );
    await Navigator.of(context).push(route);
    await route.completed;
    if (mounted) {
      setState(() => _routeOpen = false);
      if (_session.version == version &&
          ModalRoute.of(context)?.isCurrent == true &&
          widget.onJourneyCompleted != null) {
        final complete = widget.onJourneyCompleted!;
        complete(_manualLocation);
        Navigator.of(context).pop();
      }
    }
  }

  @override
  void dispose() {
    _session.removeListener(_clearPriorSession);
    _controller.dispose();
    if (widget.session == null) _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.title ?? 'ONB-08 · Permission fixture')),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final busy = _routeOpen || _controller.isBusy;
          final location = _controller.location;
          final notifications = _controller.notifications;
          return ListView(
            padding: const EdgeInsets.all(BaterikuSpace.space16),
            children: [
              Text(
                widget.scenario.label,
                style: BaterikuTypography.headingCompact.toTextStyle(
                  color: BaterikuSemanticColors.textPrimary,
                ),
              ),
              const SizedBox(height: BaterikuSpace.space8),
              const Text('Development fixture · simulated OS results'),
              const SizedBox(height: BaterikuSpace.space16),
              if (!_notificationOnly &&
                  widget.scenario != PermissionPreviewScenario.manual)
                BaterikuButton(
                  label: 'Check location permission',
                  onPressed: busy ? null : () => _openLocation(),
                ),
              if (widget.scenario ==
                  PermissionPreviewScenario.locationUnavailable)
                Padding(
                  padding: const EdgeInsets.only(top: BaterikuSpace.space12),
                  child: BaterikuButton(
                    label: 'Simulate location lookup failure',
                    variant: ButtonVariant.secondary,
                    onPressed: busy
                        ? null
                        : () => _openLocation(lookupFailure: true),
                  ),
                ),
              if (widget.scenario == PermissionPreviewScenario.manual)
                BaterikuButton(
                  label: 'Choose location manually',
                  onPressed: busy ? null : _chooseManual,
                ),
              if (_notificationOnly ||
                  _returnResult != null &&
                      widget.scenario !=
                          PermissionPreviewScenario.protectedContext)
                Padding(
                  padding: const EdgeInsets.only(top: BaterikuSpace.space12),
                  child: BaterikuButton(
                    label: 'Check notification permission',
                    variant: ButtonVariant.secondary,
                    onPressed: busy ? null : _checkNotifications,
                  ),
                ),
              const SizedBox(height: BaterikuSpace.space16),
              if (_returnResult != null)
                Semantics(liveRegion: true, child: Text(_returnResult!)),
              if (location != null)
                Text('Location permission: ${location.access.status.name}'),
              if (location?.availability != null)
                Text('Fixture lookup: ${location!.availability!.name}'),
              if (_manualLocation != null)
                Text('New-service location: ${_manualLocation!.title}'),
              if (notifications != null) ...[
                Text('Notification permission: ${notifications.status.name}'),
                Text(
                  _controller.notificationAuthorized
                      ? 'Notification permission acknowledged · delivery not connected'
                      : 'Push disabled',
                ),
              ],
              Text('Location status reads: ${_fixture.locationReads}'),
              Text(
                'Location permission requests: ${_fixture.locationRequests}',
              ),
              Text('Settings visits: ${_fixture.settingsVisits}'),
              Text('Notification requests: ${_fixture.notificationRequests}'),
              if (_continued) const Text('Continued to account confirmation'),
              if (widget.scenario == PermissionPreviewScenario.protectedContext)
                Padding(
                  padding: const EdgeInsets.only(top: BaterikuSpace.space16),
                  child: BaterikuButton(
                    label: 'Continue to sign in',
                    onPressed: busy ? null : () => Navigator.of(context).pop(),
                  ),
                )
              else if (widget.onJourneyCompleted != null ||
                  notifications != null ||
                  _returnResult == 'Location permission acknowledged' ||
                  _manualLocation != null)
                Padding(
                  padding: const EdgeInsets.only(top: BaterikuSpace.space16),
                  child: BaterikuButton(
                    label: 'Continue',
                    onPressed: busy ? null : _continue,
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}
