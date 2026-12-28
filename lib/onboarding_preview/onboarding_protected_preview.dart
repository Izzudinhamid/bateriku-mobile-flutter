import 'package:material_ui/material_ui.dart';

import '../app/navigation/app_navigation_controller.dart';
import '../app/navigation/app_route.dart';
import '../app/state/confirmed_session.dart';
import '../design_system/theme/bateriku_theme.dart';
import '../design_system/tokens/bateriku_tokens.dart';
import '../design_system/widgets/bateriku_app_header.dart';
import '../design_system/widgets/bateriku_button.dart';
import '../design_system/widgets/bateriku_navigation.dart';
import '../features/onboarding/screens/onboarding_session_expired_screen.dart';
import '../features/onboarding/screens/onboarding_sign_in_gate.dart';
import '../features/onboarding/state/onboarding_entry_controller.dart';
import '../features/onboarding/state/onboarding_otp_controller.dart';
import '../features/onboarding/state/onboarding_protected_controller.dart';
import 'onboarding_otp_preview.dart';
import 'onboarding_phone_preview.dart';
import 'onboarding_profile_fixture.dart';

enum ProtectedPreviewScenario {
  returning('Protected actions · Returning customer'),
  newCustomer('Protected actions · New customer'),
  expired('Protected actions · Session expiry'),
  denied('Protected actions · Authorization refused'),
  stale('Protected actions · Late and duplicate results');

  const ProtectedPreviewScenario(this.label);
  final String label;
}

/// Deterministic Home-origin and destination handoffs for ONB-06. The real
/// gate and authentication screens are shared with the other previews.
/// HOME-03 and all destination feature implementations remain separate.
class OnboardingProtectedPreview extends StatefulWidget {
  const OnboardingProtectedPreview({
    super.key,
    required this.scenario,
    this.reviewPermissions,
  });

  final ProtectedPreviewScenario scenario;
  final Future<void> Function(BuildContext, ConfirmedSession)?
  reviewPermissions;

  @override
  State<OnboardingProtectedPreview> createState() =>
      _OnboardingProtectedPreviewState();
}

class _OnboardingProtectedPreviewState
    extends State<OnboardingProtectedPreview> {
  static const booking = AppRoute.batteryPurchase((
    draftId: 'fixture-public-draft-06',
    vehicleId: null,
  ));
  static const privateRecord = (
    id: 'fixture-private-order',
    fulfilment: FulfilmentContext.roadsideBattery,
  );
  late final _session = ConfirmedSession(
    accountId: widget.scenario == ProtectedPreviewScenario.expired
        ? OnboardingOtpFixture.accountId
        : null,
  );
  late final _navigation = AppNavigationController(
    initialAccountId: _session.accountId,
    accessPolicy: (route) => switch (route.destination) {
      AppDestination.home || AppDestination.signIn => RouteAccess.public,
      AppDestination.notifications ||
      AppDestination.addVehicle ||
      AppDestination.batteryPurchase => RouteAccess.signInRequired,
      _ => RouteAccess.unavailable,
    },
    authorizeAction: (route, accountId) =>
        widget.scenario != ProtectedPreviewScenario.denied &&
        (accountId == OnboardingOtpFixture.accountId ||
            accountId == OnboardingProfileFixture.accountId) &&
        (route == const AppRoute.notifications() ||
            route == const AppRoute.addVehicle() ||
            route == booking),
    resolveRecord: (_, _) async => RecordAccess.unavailable,
  );
  late final _protected = OnboardingProtectedController(
    navigation: _navigation,
    session: _session,
  );
  final _scroll = ScrollController();
  final _focus = {
    'notifications': FocusNode(debugLabel: 'Notifications origin'),
    'addVehicle': FocusNode(debugLabel: 'Add vehicle origin'),
    'booking': FocusNode(debugLabel: 'Booking origin'),
    'expire': FocusNode(debugLabel: 'Expire session origin'),
  };
  bool _busy = false;
  String? _checkResults;

  @override
  void initState() {
    super.initState();
    if (widget.scenario == ProtectedPreviewScenario.expired) {
      _navigation.updateHomeContext((
        category: HomeCategory.carServices,
        vehicleId: 'fixture-private-vehicle',
        activeBooking: privateRecord,
      ));
    }
  }

  Future<String?> _authenticate(BuildContext context) async {
    final attempt = _protected.activeAttempt;
    final review = widget.reviewPermissions;
    if (review != null) {
      await review(context, _session);
      if (!context.mounted || _protected.activeAttempt != attempt) return null;
    }
    final route = MaterialPageRoute<String>(
      builder: (_) => OnboardingPhonePreview(
        intent: OnboardingAuthIntent.signIn,
        returnToEntryHost: true,
        protectedSession: _session,
        verifiedCustomer:
            widget.scenario == ProtectedPreviewScenario.newCustomer
            ? const OtpNewCustomer()
            : const OtpReturningCustomer(OnboardingOtpFixture.accountId),
      ),
    );
    final result = await Navigator.of(context).push(route);
    await route.completed;
    return result;
  }

  Future<String?> _gate(OnboardingSignInGateKind kind) async {
    final route = MaterialPageRoute<String>(
      builder: (_) => _GateHost(kind: kind, authenticate: _authenticate),
    );
    final result = await Navigator.of(context).push(route);
    await route.completed;
    return result;
  }

  Future<void> _open(AppRoute route, String focusKey) async {
    if (_busy) return;
    setState(() => _busy = true);
    final offset = _scroll.offset;
    try {
      var outcome = await _navigation.open(route, returnFocus: focusKey);
      if (!mounted) return;
      if (outcome == NavigationOutcome.signInRequired) {
        final attempt = _protected.activeAttempt!;
        final pending = _navigation.pendingDestination!;
        final account = switch (pending.destination) {
          AppDestination.notifications => await _gate(
            OnboardingSignInGateKind.notifications,
          ),
          AppDestination.addVehicle => await _gate(
            OnboardingSignInGateKind.vehicle,
          ),
          _ => await _authenticateFromOrigin(),
        };
        if (!mounted) return;
        if (account == null) {
          _protected.cancel(attempt);
          return;
        }
        outcome = await _protected.confirm(attempt, account);
      }
      if (!mounted || outcome == NavigationOutcome.ignored) return;
      if (outcome == NavigationOutcome.opened ||
          outcome == NavigationOutcome.recovery) {
        final entry = _navigation.current;
        if (entry.route.destination != AppDestination.home) {
          final page = MaterialPageRoute<void>(
            builder: (_) => _DestinationHandoff(route: entry.route),
          );
          await Navigator.of(context).push(page);
          await page.completed;
          if (mounted) _navigation.pageRemoved(entry.id);
        }
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _restoreOrigin(offset, focusKey);
      }
    }
  }

  Future<String?> _authenticateFromOrigin() => _authenticate(context);

  void _restoreOrigin(double offset, String fallbackFocus) {
    final restoration = _navigation.restoration;
    final focus = _focus[restoration?.focusKey ?? fallbackFocus];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      if (_scroll.hasClients) {
        _scroll.jumpTo(offset.clamp(0, _scroll.position.maxScrollExtent));
      }
      focus?.requestFocus();
    });
  }

  Future<void> _expire() async {
    if (_busy) return;
    setState(() => _busy = true);
    final offset = _scroll.offset;
    _protected.expireSession();
    final page = MaterialPageRoute<String>(
      builder: (_) =>
          _ExpiryHost(authenticate: _authenticate, protected: _protected),
    );
    await Navigator.of(context).push(page);
    await page.completed;
    if (mounted) setState(() => _busy = false);
    if (mounted) _restoreOrigin(offset, 'expire');
  }

  Future<void> _checkCallbacks() async {
    if (_busy) return;
    setState(() => _busy = true);
    _protected.expireSession();
    await _navigation.open(const AppRoute.notifications());
    final old = _protected.activeAttempt!;
    _protected.cancel(old);
    await _navigation.open(const AppRoute.addVehicle());
    final current = _protected.activeAttempt!;
    final stale = await _protected.confirm(old, OnboardingOtpFixture.accountId);
    final latest = await _protected.confirm(
      current,
      OnboardingOtpFixture.accountId,
    );
    final duplicate = await _protected.confirm(
      current,
      OnboardingOtpFixture.accountId,
    );
    final exact = _navigation.current.route == const AppRoute.addVehicle();
    _navigation.returnHome();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _checkResults =
          'Cancelled result: ${stale.name}\n'
          'Current result: ${latest.name}\n'
          'Duplicate result: ${duplicate.name}\n'
          'Exact Add Vehicle intent: ${exact ? "preserved" : "failed"}';
    });
  }

  @override
  void dispose() {
    _navigation.dispose();
    _session.dispose();
    _scroll.dispose();
    for (final node in _focus.values) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: BaterikuSemanticColors.surfaceCanvas,
    appBar: AppBar(
      title: const Text('Home · fixture'),
      actions: [
        BaterikuHeaderAction(
          kind: BaterikuHeaderActionKind.notification,
          focusNode: _focus['notifications'],
          onPressed: _busy
              ? null
              : () => _open(const AppRoute.notifications(), 'notifications'),
        ),
      ],
    ),
    body: SafeArea(
      child: ListView(
        controller: _scroll,
        padding: const EdgeInsets.all(BaterikuSpace.space16),
        children: [
          Text(
            widget.scenario.label,
            style: BaterikuTypography.headingCompact.toTextStyle(
              color: BaterikuSemanticColors.textPrimary,
            ),
          ),
          const SizedBox(height: BaterikuSpace.space16),
          Text(
            _session.accountId == null
                ? 'Guest · public browsing'
                : 'Confirmed fixture session',
          ),
          const SizedBox(height: BaterikuSpace.space16),
          Row(
            spacing: BaterikuSpace.space8,
            children: [
              for (final (category, label) in const [
                (HomeCategory.roadside, 'Roadside'),
                (HomeCategory.carServices, 'Car Services'),
                (HomeCategory.essential, 'Essential'),
              ])
                Expanded(
                  child: BaterikuTab(
                    variant: BaterikuTabVariant.home,
                    label: label,
                    selected: _navigation.homeContext.category == category,
                    onSelected: _busy
                        ? null
                        : () => setState(() {
                            _navigation.updateHomeContext((
                              category: category,
                              vehicleId: _navigation.homeContext.vehicleId,
                              activeBooking:
                                  _navigation.homeContext.activeBooking,
                            ));
                          }),
                  ),
                ),
            ],
          ),
          const SizedBox(height: BaterikuSpace.space16),
          Text('Selected category: ${_navigation.homeContext.category.name}'),
          if (_navigation.homeContext.vehicleId case final vehicle?)
            Text(vehicle),
          if (_navigation.homeContext.activeBooking case final record?)
            Text(record.id),
          const SizedBox(height: BaterikuSpace.space16),
          BaterikuButton(
            label: 'Add your vehicle',
            focusNode: _focus['addVehicle'],
            onPressed: _busy
                ? null
                : () => _open(const AppRoute.addVehicle(), 'addVehicle'),
          ),
          const SizedBox(height: BaterikuSpace.space16),
          BaterikuButton(
            label: 'Expire session',
            variant: ButtonVariant.secondary,
            focusNode: _focus['expire'],
            onPressed: _busy || _session.accountId == null ? null : _expire,
          ),
          const SizedBox(height: BaterikuSpace.space16),
          const Text(
            'Internal preview · select a category and scroll to test return to the originating context.',
          ),
          if (widget.scenario == ProtectedPreviewScenario.stale) ...[
            const SizedBox(height: BaterikuSpace.space16),
            BaterikuButton(
              label: 'Run delayed and duplicate result check',
              onPressed: _busy ? null : _checkCallbacks,
            ),
            if (_checkResults case final results?)
              Semantics(liveRegion: true, child: Text(results)),
          ],
          const SizedBox(height: BaterikuSpace.space24),
          const Text('Public booking context · fixture only'),
          const SizedBox(height: BaterikuSpace.space16),
          Text('Draft: ${booking.draft!.draftId}'),
          const SizedBox(height: BaterikuSpace.space16),
          BaterikuButton(
            label: 'Resume protected booking',
            focusNode: _focus['booking'],
            onPressed: _busy ? null : () => _open(booking, 'booking'),
          ),
          const SizedBox(height: BaterikuSpace.space16),
        ],
      ),
    ),
  );
}

/// The gate remains mounted while the real phone and OTP routes are active.
/// A dismissed authentication flow returns the same cancellation outcome
/// as Not now; it cannot leave a second pending intent behind.
class _GateHost extends StatefulWidget {
  const _GateHost({required this.kind, required this.authenticate});

  final OnboardingSignInGateKind kind;
  final Future<String?> Function(BuildContext) authenticate;

  @override
  State<_GateHost> createState() => _GateHostState();
}

class _GateHostState extends State<_GateHost> {
  bool _opening = false;

  Future<void> _signIn() async {
    if (_opening) return;
    setState(() => _opening = true);
    final result = await widget.authenticate(context);
    if (mounted && ModalRoute.of(context)?.isCurrent == true) {
      Navigator.of(context).pop(result);
    }
  }

  @override
  Widget build(BuildContext context) => OnboardingSignInGate(
    kind: widget.kind,
    onSignIn: _opening ? null : _signIn,
    onCancel: () => Navigator.of(context).pop(),
  );
}

class _ExpiryHost extends StatefulWidget {
  const _ExpiryHost({required this.authenticate, required this.protected});

  final Future<String?> Function(BuildContext) authenticate;
  final OnboardingProtectedController protected;

  @override
  State<_ExpiryHost> createState() => _ExpiryHostState();
}

class _ExpiryHostState extends State<_ExpiryHost> {
  bool _opening = false;

  Future<void> _signIn() async {
    if (_opening) return;
    setState(() => _opening = true);
    final controller = widget.protected;
    await controller.navigation.open(const AppRoute.signIn());
    if (!mounted) return;
    final attempt = controller.activeAttempt!;
    final result = await widget.authenticate(context);
    if (!mounted) return;
    if (result == null) {
      controller.cancel(attempt);
      setState(() => _opening = false);
      return;
    }
    final outcome = await controller.confirm(attempt, result);
    if (!mounted) return;
    if (outcome == NavigationOutcome.opened) {
      Navigator.of(context).pop();
    } else {
      setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) => OnboardingSessionExpiredScreen(
    onSignIn: _opening ? null : _signIn,
    onContinueAsGuest: () => Navigator.of(context).pop(),
  );
}

class _DestinationHandoff extends StatelessWidget {
  const _DestinationHandoff({required this.route});

  final AppRoute route;

  @override
  Widget build(BuildContext context) {
    final title = switch (route.destination) {
      AppDestination.notifications => 'Notifications handoff',
      AppDestination.addVehicle => 'Add Vehicle handoff',
      AppDestination.batteryPurchase => 'Booking handoff',
      _ => 'Destination unavailable',
    };
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(BaterikuSpace.space16),
          children: [
            Text(
              route.destination == AppDestination.recovery
                  ? 'The current account cannot open this destination.'
                  : 'Authorized fixture destination. The feature module is pending.',
            ),
            if (route.draft case final draft?)
              Text('Resumed draft: ${draft.draftId}'),
            const SizedBox(height: BaterikuSpace.space16),
            BaterikuButton(
              label: 'Return to origin',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}
