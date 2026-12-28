import 'package:material_ui/material_ui.dart';

import '../../design_system/tokens/bateriku_tokens.dart';
import 'screens/onboarding_location_screens.dart';
import 'state/onboarding_permission_controller.dart';

typedef OnboardingLocationRecoveryCopy = ({String title, String message});

/// Route-local recovery for a customer-initiated location action. The caller
/// owns the session, platform Settings adapter, and permitted location options.
/// Return a result only after acknowledgement or explicit manual confirmation.
class OnboardingLocationFlow extends StatefulWidget {
  const OnboardingLocationFlow({
    super.key,
    required this.controller,
    required this.locations,
    required this.recoveryCopy,
    required this.openSettings,
    this.initialLocationId,
    this.manualScreenBuilder,
    this.lookupFailureBuilder,
  });

  final OnboardingPermissionController controller;
  final List<OnboardingManualLocation> locations;
  final String? initialLocationId;
  final WidgetBuilder? manualScreenBuilder;
  final Widget Function(
    VoidCallback back,
    VoidCallback? retry,
    VoidCallback? manual,
  )?
  lookupFailureBuilder;
  final OnboardingLocationRecoveryCopy Function(OnboardingLocationStatus)
  recoveryCopy;
  final Future<OnboardingSettingsExit> Function(BuildContext) openSettings;

  @override
  State<OnboardingLocationFlow> createState() => _OnboardingLocationFlowState();
}

class _OnboardingLocationFlowState extends State<OnboardingLocationFlow> {
  late final int _sessionVersion;
  bool _childOpen = false;
  bool _settingsUnavailable = false;
  bool _finished = false;

  bool get _sameSession => widget.controller.session.version == _sessionVersion;
  bool get _active =>
      mounted &&
      !_finished &&
      _sameSession &&
      ModalRoute.of(context)?.isCurrent != false;

  @override
  void initState() {
    super.initState();
    // Entering this route is an explicit customer/fixture location action.
    _sessionVersion = widget.controller.session.version;
    WidgetsBinding.instance.addPostFrameCallback((_) => _resolve());
  }

  Future<void> _resolve() async {
    if (!_active) return;
    await widget.controller.resolve(OnboardingPermissionKind.location);
    _completeAvailableLocation();
  }

  void _completeAvailableLocation() {
    if (mounted &&
        !_sameSession &&
        ModalRoute.of(context)?.isCurrent != false) {
      _finish(null);
    } else if (_active && widget.controller.locationAvailable) {
      _finish((location: widget.controller.location!, manualLocation: null));
    }
  }

  void _finish(OnboardingLocationOutcome? result) {
    if (!mounted || _finished || ModalRoute.of(context)?.isCurrent == false) {
      return;
    }
    _finished = true;
    Navigator.of(context).pop(result);
  }

  Future<void> _manual() async {
    if (!_active || _childOpen || widget.controller.isBusy) return;
    setState(() => _childOpen = true);
    final route = MaterialPageRoute<OnboardingManualLocation>(
      builder:
          widget.manualScreenBuilder ??
          (_) => OnboardingManualLocationScreen(
            locations: widget.locations,
            initialLocationId: widget.initialLocationId,
          ),
    );
    final selection = await Navigator.of(context).push(route);
    await route.completed;
    if (!mounted) return;
    setState(() => _childOpen = false);
    if (!_sameSession) {
      _finish(null);
      return;
    }
    if (_active && selection != null && widget.controller.location != null) {
      _finish((
        location: widget.controller.location!,
        manualLocation: selection,
      ));
    }
  }

  Future<void> _settings() async {
    if (!_active || _childOpen || widget.controller.isBusy) return;
    setState(() {
      _childOpen = true;
      _settingsUnavailable = false;
    });
    final result = await widget.controller.recoverLocation(
      () => widget.openSettings(context),
    );
    if (!mounted) return;
    setState(() {
      _childOpen = false;
      _settingsUnavailable = result == OnboardingSettingsExit.unavailable;
    });
    if (!_sameSession) {
      _finish(null);
      return;
    }
    if (result == OnboardingSettingsExit.chooseManually) {
      await _manual();
    } else {
      _completeAvailableLocation();
    }
  }

  @override
  void dispose() {
    // The caller awaits route completion and then rebuilds. Invalidate
    // pending work synchronously without notifying a locked widget tree.
    if (!_finished) widget.controller.cancel(notify: false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope<OnboardingLocationOutcome>(
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) {
        _finished = true;
        widget.controller.cancel(notify: false);
      }
    },
    child: ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final location = widget.controller.location;
        final busy = widget.controller.isBusy || _childOpen;
        if (location == null) {
          return Scaffold(
            backgroundColor: BaterikuLightColors.surfaceBase,
            body: SafeArea(
              child: Center(
                child: Semantics(
                  liveRegion: true,
                  child: const Text('Checking location access'),
                ),
              ),
            ),
          );
        }
        if (location.access.status == OnboardingPermissionStatus.granted &&
            location.availability ==
                OnboardingLocationAvailability.unavailable &&
            widget.lookupFailureBuilder != null) {
          return widget.lookupFailureBuilder!(
            () => _finish(null),
            busy ? null : _resolve,
            busy ? null : _manual,
          );
        }
        final copy = widget.recoveryCopy(location);
        return OnboardingLocationRecoveryScreen(
          title: copy.title,
          message: _settingsUnavailable
              ? '${copy.message}\n\nSettings could not be opened.'
              : copy.message,
          onBack: () => _finish(null),
          onManual: busy ? null : _manual,
          settingsAvailable: location.access.canOpenSettings,
          settingsLoading:
              widget.controller.isBusy && location.access.canOpenSettings,
          onSettings: busy ? null : _settings,
        );
      },
    ),
  );
}
