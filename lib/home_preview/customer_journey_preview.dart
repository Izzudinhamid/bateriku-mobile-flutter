import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app/navigation/app_navigation_controller.dart';
import '../app/navigation/app_route.dart';
import '../app/navigation/primary_navigation_shell.dart';
import '../app/state/confirmed_session.dart';
import '../app/state/screen_data.dart';
import '../design_system/theme/bateriku_theme.dart';
import '../design_system/tokens/bateriku_tokens.dart';
import '../design_system/widgets/bateriku_button.dart';
import '../design_system/widgets/bateriku_feedback_state.dart';
import '../design_system/widgets/bateriku_navigation.dart';
import '../features/account/account_screen.dart';
import '../features/account/account_history_screen.dart';
import '../features/account/state/account_controller.dart';
import '../features/home/home_dashboard_screen.dart';
import '../features/garage/garage_flow.dart';
import '../features/garage/state/garage_controller.dart';
import '../features/home/home_location_screens.dart';
import '../features/home/home_discovery.dart';
import '../features/home/home_service_grid.dart';
import '../features/home/state/home_dashboard_controller.dart';
import '../features/home/state/home_events.dart';
import '../features/onboarding/onboarding_entry.dart';
import '../features/onboarding/onboarding_location_flow.dart';
import '../features/onboarding/screens/onboarding_location_screens.dart';
import '../features/onboarding/screens/onboarding_session_expired_screen.dart';
import '../features/onboarding/screens/onboarding_sign_in_gate.dart';
import '../features/onboarding/screens/onboarding_welcome_screen.dart';
import '../features/onboarding/state/onboarding_entry_controller.dart';
import '../features/onboarding/state/onboarding_permission_controller.dart';
import '../features/onboarding/state/onboarding_protected_controller.dart';
import '../onboarding_preview/onboarding_permission_fixture.dart';
import '../onboarding_preview/onboarding_permission_preview.dart';
import '../onboarding_preview/onboarding_phone_preview.dart';
import '../onboarding_preview/onboarding_otp_preview.dart';
import '../onboarding_preview/onboarding_profile_fixture.dart';
import 'account_fixture.dart';
import 'home_fixture.dart';
import 'garage_fixture.dart';
import 'home_notifications_preview.dart';

/// Independent internal host. All authentication, permission and Home reads
/// here are fixtures; the feature screens and shared route/state contracts
/// are the actual implementations.
class CustomerJourneyPreviewApp extends StatelessWidget {
  const CustomerJourneyPreviewApp({
    super.key,
    this.scenario = HomePreviewScenario.welcome,
    this.events = const HomeEvents(),
    this.accountScenario = AccountPreviewScenario.standard,
    this.accountQa = false,
    this.garageScenario = GaragePreviewScenario.standard,
    this.garageEvents = const GarageEvents(),
  });

  final HomePreviewScenario scenario;
  final HomeEvents events;
  final AccountPreviewScenario accountScenario;
  final bool accountQa;
  final GaragePreviewScenario garageScenario;
  final GarageEvents garageEvents;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Bateriku Customer Journey Preview',
    theme: BaterikuTheme.verifiedLight,
    home: _JourneyHost(
      scenario: scenario,
      events: events,
      accountScenario: accountScenario,
      accountQa: accountQa,
      garageScenario: garageScenario,
      garageEvents: garageEvents,
    ),
  );
}

class _JourneyHost extends StatefulWidget {
  const _JourneyHost({
    required this.scenario,
    required this.events,
    required this.accountScenario,
    required this.accountQa,
    required this.garageScenario,
    required this.garageEvents,
  });
  final HomePreviewScenario scenario;
  final HomeEvents events;
  final AccountPreviewScenario accountScenario;
  final bool accountQa;
  final GaragePreviewScenario garageScenario;
  final GarageEvents garageEvents;

  @override
  State<_JourneyHost> createState() => _JourneyHostState();
}

class _JourneyHostState extends State<_JourneyHost> {
  late final _garageFixture = GarageFixture(
    widget.scenario,
    widget.garageScenario,
  );
  late final _fixture = HomeFixture(
    widget.scenario,
    garageVehicles: _garageFixture.homeVehicles,
  );
  late final _garage = GarageController(
    session: _session,
    repository: _garageFixture,
    events: widget.garageEvents,
  );
  late final _session = ConfirmedSession(accountId: _fixture.initialAccount);
  late final _accountFixture = AccountFixture(
    _fixture,
    widget.accountScenario,
    additionalRecords: _garageFixture.additionalHistory,
  );
  late final _account = AccountController(
    session: _session,
    loadSummary: _accountFixture.loadSummary,
    loadHistory: _accountFixture.loadHistory,
  );
  late final _navigation = AppNavigationController(
    initialAccountId: _session.accountId,
    accessPolicy: (route) => switch (route.destination) {
      AppDestination.home ||
      AppDestination.marketplace ||
      AppDestination.account ||
      AppDestination.batteryPurchase => RouteAccess.public,
      AppDestination.rewards
          when widget.accountScenario == AccountPreviewScenario.unavailable =>
        RouteAccess.unavailable,
      AppDestination.garage when route.vehicleId == null => RouteAccess.public,
      AppDestination.rewards ||
      AppDestination.receipt ||
      AppDestination.garage ||
      AppDestination.addVehicle ||
      AppDestination.ordersAndBookings ||
      AppDestination.notifications ||
      AppDestination.tracking => RouteAccess.signInRequired,
      _ => RouteAccess.unavailable,
    },
    resolveRecord: _accountFixture.resolveRecord,
    authorizeAction: (route, account) =>
        _fixture.isKnownAccount(account) &&
        (route.vehicleId == null ||
            _garageFixture.record(route.vehicleId!, account) != null),
  );
  late final _entry = OnboardingEntryController(
    readSession: () async =>
        const ReadValue(SignedOutSession(showWalkthrough: false)),
    session: _session,
    navigation: _navigation,
  );
  late final _protected = OnboardingProtectedController(
    navigation: _navigation,
    session: _session,
  );
  late final _home = HomeDashboardController(
    session: _session,
    navigation: _navigation,
    loadVehicles: _fixture.loadVehicles,
    loadBookings: _fixture.loadBookings,
    loadUnread: _fixture.loadUnread,
    events: widget.events,
  );
  final _presentedRoutes = <Route<dynamic>>[];
  late bool _showHome = widget.scenario != HomePreviewScenario.welcome;
  bool _expired = false;
  AppRoute? _expiredDestination;
  bool _routeOpen = false;
  final _openingOrigins = <int>{};

  @override
  void initState() {
    super.initState();
    _garageFixture.bookingHistory = _fixture.records;
    _session.addListener(_fixture.clearNotificationRead);
    _session.addListener(_accountFixture.clearReadCounts);
    // Initialize the dashboard before authentication so it observes the
    // confirmed-session transition from Welcome as well as direct Home.
    unawaited(_initialLoad());
    if (_showHome) {
      widget.events.record(HomeEventKind.viewed, HomeEventOutcome.entry);
    }
  }

  Future<void> _initialLoad() async {
    final version = _session.version;
    if (_session.accountId != null) {
      _home.setLocation(
        OnboardingPermissionFixture.sampleLocation,
        sessionVersion: _session.version,
      );
    }
    await _home.load();
    if (!mounted || _session.version != version) return;
    if (widget.scenario == HomePreviewScenario.offlineCached) {
      await Future.wait([_home.retryVehicles(), _home.retryBookings()]);
    }
    if (mounted &&
        _session.version == version &&
        widget.scenario == HomePreviewScenario.expired) {
      _protected.expireSession();
      setState(() => _expired = true);
    }
  }

  Future<T?> _push<T>(WidgetBuilder builder, {int? sessionVersion}) async {
    if (!mounted) return null;
    final route = MaterialPageRoute<T>(
      builder: (context) {
        if (sessionVersion == null) return builder(context);
        return ListenableBuilder(
          listenable: _session,
          builder: (context, _) => _session.version == sessionVersion
              ? builder(context)
              : _PreviewPage(
                  title: 'Destination unavailable',
                  children: [
                    const Text('Your session changed. Return to Home.'),
                    BaterikuButton(
                      label: 'Back to Home',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
        );
      },
    );
    _presentedRoutes.add(route);
    try {
      final result = await Navigator.of(context).push(route);
      await route.completed;
      return result;
    } finally {
      _presentedRoutes.remove(route);
    }
  }

  Future<String?> _phone(
    OnboardingAuthIntent intent, {
    bool confirmation = false,
  }) => _push<String>(
    (_) => OnboardingPhonePreview(
      intent: intent,
      returnToEntryHost: true,
      protectedSession: _session,
      showSignedInConfirmation: confirmation,
    ),
  );

  Future<void> _welcomeAuth(
    BuildContext context,
    OnboardingAuthIntent intent,
  ) async {
    final attempt = _entry.activeAttempt;
    if (attempt == null) return;
    final result = await _phone(intent, confirmation: true);
    if (!mounted || result == null) return;
    await _entry.completeSignIn(result, attempt: attempt);
    if (!mounted ||
        _session.version != attempt.sessionVersion + 1 ||
        _session.accountId != result ||
        _entry.phase != OnboardingEntryPhase.signedInHome) {
      return;
    }
    setState(() => _showHome = true);
    widget.events.record(HomeEventKind.viewed, HomeEventOutcome.entry);
    if (intent == OnboardingAuthIntent.createAccount) {
      final version = _session.version;
      await _push<void>(
        (_) => OnboardingPermissionPreview(
          scenario: PermissionPreviewScenario.locationDenied,
          title: 'Permission review · fixture',
          session: _session,
          onJourneyCompleted: (place) {
            if (place != null && mounted) {
              _home.setLocation(place, sessionVersion: version);
            }
          },
        ),
      );
    }
  }

  Future<String?> _gate(AppRoute route) async {
    final isNotifications = route.destination == AppDestination.notifications;
    return _push<String>(
      (gateContext) => OnboardingSignInGate(
        kind: isNotifications
            ? OnboardingSignInGateKind.notifications
            : OnboardingSignInGateKind.vehicle,
        onCancel: () => Navigator.of(gateContext).pop(),
        onSignIn: () async {
          if (ModalRoute.of(gateContext)?.isCurrent != true) return;
          final account = await _phone(OnboardingAuthIntent.signIn);
          if (gateContext.mounted &&
              account != null &&
              ModalRoute.of(gateContext)?.isCurrent == true) {
            Navigator.of(gateContext).pop(account);
          }
        },
      ),
    );
  }

  /// Account's guest CTA uses the same Welcome and Phone screens, retaining
  /// the initiating Account entry in the shared navigation coordinator.
  Future<String?> _accountAuth({required bool confirmation}) => _push<String>(
    (welcomeContext) => OnboardingWelcomeScreen(
      onBack: () => Navigator.of(welcomeContext).pop(),
      onCreateAccount: () => _finishAccountAuth(
        welcomeContext,
        OnboardingAuthIntent.createAccount,
        confirmation: confirmation,
      ),
      onSignIn: () => _finishAccountAuth(
        welcomeContext,
        OnboardingAuthIntent.signIn,
        confirmation: confirmation,
      ),
    ),
  );

  Future<void> _finishAccountAuth(
    BuildContext welcomeContext,
    OnboardingAuthIntent intent, {
    required bool confirmation,
  }) async {
    if (ModalRoute.of(welcomeContext)?.isCurrent != true) return;
    final account = await _phone(intent, confirmation: confirmation);
    if (welcomeContext.mounted &&
        account != null &&
        ModalRoute.of(welcomeContext)?.isCurrent == true) {
      Navigator.of(welcomeContext).pop(account);
    }
  }

  Future<void> _openRoute(
    AppRoute route, {
    NavigationEntry? origin,
    bool bottomSelection = false,
  }) async {
    final nested = origin != null;
    final entry = origin ?? _navigation.current;
    final primary =
        route.isPrimaryDestination &&
        (bottomSelection || entry.id == _navigation.primaryEntry.id);
    if ((!nested && _routeOpen) ||
        _navigation.current.id != entry.id ||
        (route.destination == AppDestination.home && !primary) ||
        !_openingOrigins.add(entry.id)) {
      return;
    }
    if (!nested) _routeOpen = true;
    try {
      final outcome = await (primary
          ? _navigation.selectPrimary(
              route,
              returnFocus: route.destination.name,
              preserveOrigin: !bottomSelection,
            )
          : _navigation.open(route, returnFocus: route.destination.name));
      if (!mounted || outcome == NavigationOutcome.ignored) return;
      if (_navigation.current.route.destination == AppDestination.signIn) {
        final attempt = _protected.activeAttempt;
        if (attempt == null) return;
        final account =
            outcome == NavigationOutcome.signInRequired &&
                (route.destination == AppDestination.notifications ||
                    route.destination == AppDestination.addVehicle ||
                    route.destination == AppDestination.garage)
            ? await _gate(route)
            : (entry.route.destination == AppDestination.account ||
                  entry.route.destination == AppDestination.garage)
            ? await _accountAuth(
                confirmation: outcome != NavigationOutcome.signInRequired,
              )
            : await _phone(
                OnboardingAuthIntent.signIn,
                confirmation: outcome != NavigationOutcome.signInRequired,
              );
        if (!mounted) return;
        if (account == null) {
          _protected.cancel(attempt);
          return;
        }
        if (await _protected.confirm(attempt, account) ==
                NavigationOutcome.ignored ||
            !mounted) {
          return;
        }
      }
      if (!mounted) return;
      if (_expired && _session.accountId != null) {
        setState(() {
          _expired = false;
          _expiredDestination = null;
        });
      }
      final opened = _navigation.current;
      if (primary &&
          opened.id == _navigation.primaryEntry.id &&
          opened.route == route) {
        if (opened.route.destination == AppDestination.account) {
          unawaited(_account.ensureSummaryLoaded());
        }
        if (bottomSelection) _removePresentedRoutes();
        _home.syncNavigationContext();
        return;
      }
      if (opened.id == entry.id ||
          opened.route.destination == AppDestination.home) {
        return;
      }
      if (opened.route.destination == AppDestination.tracking) {
        widget.events.record(
          HomeEventKind.trackingOpened,
          HomeEventOutcome.success,
        );
      } else if (route.destination == AppDestination.tracking) {
        widget.events.record(
          HomeEventKind.trackingOpened,
          HomeEventOutcome.failure,
        );
      }
      final sessionVersion = _session.version;
      if (opened.route.destination == AppDestination.account) {
        unawaited(_account.loadSummary());
      } else if (opened.route.destination == AppDestination.ordersAndBookings) {
        unawaited(_account.loadHistory());
      }
      await _push<void>(
        (pageContext) => _destinationPage(pageContext, opened, sessionVersion),
        // Account is public and remains mounted during sign-in. All private
        // destinations are replaced by safe recovery on session changes.
        sessionVersion:
            (opened.route.destination == AppDestination.account ||
                (opened.route.destination == AppDestination.garage &&
                    opened.route.vehicleId == null))
            ? null
            : sessionVersion,
      );
      if (!mounted) return;
      _navigation.pageRemoved(opened.id);
      _home.syncNavigationContext();
    } finally {
      _openingOrigins.remove(entry.id);
      if (!nested) _routeOpen = false;
    }
  }

  Widget _destinationPage(
    BuildContext context,
    NavigationEntry entry,
    int version, {
    bool inPrimaryShell = false,
  }) {
    final route = entry.route;
    void open(AppRoute next) => unawaited(_openRoute(next, origin: entry));
    void back() {
      if (inPrimaryShell) {
        _backFromPrimary();
      } else {
        Navigator.of(context).pop();
      }
    }

    void recoverSession() => _replaceFixtureSession(
      null,
      expired: true,
      resume: route.destination == AppDestination.account ? null : route,
    );
    return switch (route.destination) {
      AppDestination.garage || AppDestination.addVehicle => GarageFlow(
        controller: _garage,
        initialAdd: route.destination == AppDestination.addVehicle,
        initialVehicleId: route.vehicleId,
        onAuthenticate: () => _authenticateGarageDraft(entry),
        onSignIn: () => open(const AppRoute.signIn()),
        showBottomNavigation: !inPrimaryShell,
        onDestination: _destination,
        onChanged: () => unawaited(_home.retryVehicles()),
        onBookBattery: (id) => open(
          AppRoute.batteryPurchase((
            draftId: 'fixture-garage-battery',
            vehicleId: id,
          )),
        ),
        onHistoryRecord: (reference) => open(AppRoute.tracking(reference)),
        serviceUnavailable:
            widget.garageScenario == GaragePreviewScenario.unavailableService,
      ),
      AppDestination.account => AccountScreen(
        controller: _account,
        onNavigate: open,
        onSignOut: _signOut,
        showBottomNavigation: !inPrimaryShell,
        onDestination: _destination,
        onSessionRecovery: recoverSession,
        developmentControls: widget.accountQa
            ? _AccountQaControls(
                onSignOut: () => _replaceFixtureSession(null),
                onSwitchAccount: () => _replaceFixtureSession(
                  _session.accountId == OnboardingOtpFixture.accountId
                      ? OnboardingProfileFixture.accountId
                      : OnboardingOtpFixture.accountId,
                ),
                onExpire: recoverSession,
                onHistory: () => open(const AppRoute.ordersAndBookings()),
                onRewards: () => open(const AppRoute.rewards()),
                onNotifications: () => open(const AppRoute.notifications()),
              )
            : null,
      ),
      AppDestination.ordersAndBookings => AccountHistoryScreen(
        controller: _account,
        onBack: back,
        onRecord: (reference) => open(AppRoute.tracking(reference)),
        onMarketplace: () => open(const AppRoute.marketplace()),
        onSessionRecovery: recoverSession,
        developmentControls: widget.accountQa
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: BaterikuSpace.space8,
                children: [
                  BaterikuButton(
                    label: 'Refresh history · fixture QA',
                    variant: ButtonVariant.secondary,
                    onPressed: _account.loadHistory,
                  ),
                  BaterikuButton(
                    label: 'Expire session · fixture QA',
                    variant: ButtonVariant.secondary,
                    onPressed: recoverSession,
                  ),
                ],
              )
            : null,
      ),
      AppDestination.tracking => _recordPage(
        route.record!,
        back,
        recoverSession,
      ),
      AppDestination.notifications => HomeNotificationsPreview(
        showExamples: _fixture.hasNotificationExamples(_session.accountId),
        allRead: _fixture.notificationsRead,
        onMarkAllRead: () {
          if (mounted && _session.version == version) {
            _fixture.markAllNotificationsRead(_session.accountId);
            unawaited(_home.retryUnread());
          }
        },
      ),
      _ => _DestinationHandoff(
        route: route,
        onBack: back,
        newServiceLocation: route.destination == AppDestination.batteryPurchase
            ? _home.location?.title
            : null,
        returnToOrigin: _navigation.entries.length > 2,
        onConfirmBooking:
            widget.accountQa &&
                route.destination == AppDestination.batteryPurchase &&
                _session.accountId != null
            ? () {
                if (_session.version != version ||
                    _navigation.current.id != entry.id ||
                    _openingOrigins.contains(entry.id)) {
                  return;
                }
                final booking = _fixture.confirmFixtureBooking(
                  _session.accountId,
                  vehicleId: route.draft?.vehicleId,
                );
                if (booking == null) return;
                unawaited(_home.retryBookings());
                open(AppRoute.receipt(booking.reference));
              }
            : null,
      ),
    };
  }

  Widget _recordPage(
    RecordReference reference,
    VoidCallback back,
    VoidCallback recoverSession,
  ) {
    final record = _accountFixture.findRecord(reference, _session.accountId);
    return record == null
        ? const _DestinationHandoff(route: AppRoute.recovery())
        : AccountRecordDetailScreen(
            record: record,
            onBack: back,
            developmentControls: widget.accountQa
                ? BaterikuButton(
                    label: 'Expire session · fixture QA',
                    variant: ButtonVariant.secondary,
                    onPressed: recoverSession,
                  )
                : null,
          );
  }

  /// The approved Account action ends the confirmed fixture session and
  /// removes its entire route history. Live revocation belongs to Auth.
  void _signOut() {
    if (!mounted || _session.accountId == null) return;
    _entry.replaceSession(null);
    Navigator.of(context).popUntil((route) => route.isFirst);
    setState(() {
      _showHome = false;
      _expired = false;
      _expiredDestination = null;
    });
  }

  // These internal QA and recovery scenarios land on the public Home fixture.
  void _replaceFixtureSession(
    String? account, {
    bool expired = false,
    AppRoute? resume,
  }) {
    if (!mounted) return;
    _protected.replaceSession(account);
    Navigator.of(context).popUntil((route) => route.isFirst);
    setState(() {
      _expired = expired;
      _expiredDestination = expired ? resume : null;
    });
  }

  void _destination(BaterikuDestination destination) {
    unawaited(
      _openRoute(
        PrimaryNavigationShell.routeFor(destination),
        origin: _navigation.current,
        bottomSelection: true,
      ),
    );
  }

  void _backFromPrimary() {
    if (_navigation.current.id != _navigation.primaryEntry.id) return;
    _navigation.back();
    _home.syncNavigationContext();
  }

  // A tab selection from a hierarchical Garage list removes the intervening
  // host routes immediately. Ordinary detail Back continues to use Navigator.
  void _removePresentedRoutes() {
    final navigator = Navigator.of(context);
    for (final route in _presentedRoutes.reversed.toList()) {
      if (route.isActive) navigator.removeRoute(route);
    }
  }

  Future<void> _service(HomeService service) async {
    if (_routeOpen) return;
    widget.events.record(
      service == HomeService.batteryPurchase
          ? HomeEventKind.batterySelected
          : HomeEventKind.quickServiceSelected,
      HomeEventOutcome.entry,
    );
    if (service.category == HomeCategory.carServices &&
        HomeFixture.outsideWorkshopCoverage(_home.location)) {
      await _coverageRecovery();
      return;
    }
    if (service == HomeService.batteryPurchase) {
      await _openRoute(
        AppRoute.batteryPurchase((
          draftId: 'fixture-home-battery',
          vehicleId: _home.vehicles.state.currentData == null
              ? null
              : _home.vehicle?.id,
        )),
      );
      return;
    }
    _routeOpen = true;
    try {
      await _push<void>(
        (context) => _RecoveryScreen(
          title: service.label,
          messageTitle: service.category == HomeCategory.essential
              ? 'Coming Soon'
              : 'Temporarily unavailable',
          message: service.category == HomeCategory.essential
              ? 'This service is awaiting availability approval.'
              : 'This service isn’t available right now. Please try again.',
          canRetry: service.category != HomeCategory.essential,
        ),
      );
    } finally {
      _routeOpen = false;
    }
  }

  Future<void> _vehicle() async {
    if (_routeOpen) return;
    if (_home.vehicle == null) {
      widget.events.record(
        HomeEventKind.addVehicleSelected,
        HomeEventOutcome.entry,
      );
      await _openRoute(const AppRoute.addVehicle());
      return;
    }
    final data = _home.vehicles.state.currentData;
    if (data == null) return;
    _routeOpen = true;
    final version = _session.version;
    final selection = await _push<String>(
      (_) => _VehicleChooser(
        vehicles: data.vehicles,
        selectedId: _home.vehicle?.id,
      ),
      sessionVersion: version,
    );
    _routeOpen = false;
    if (!mounted || version != _session.version || selection == null) return;
    if (selection == _VehicleChooser.viewAll) {
      await _openRoute(const AppRoute.garage());
    } else {
      _home.selectVehicle(selection);
    }
  }

  Future<void> _bookings() async {
    if (_routeOpen || _home.bookings.state.currentData == null) return;
    _routeOpen = true;
    final version = _session.version;
    final selected = await _push<RecordReference>(
      (_) => _ActiveBookings(bookings: _home.activeBookings),
      sessionVersion: version,
    );
    _routeOpen = false;
    if (mounted && version == _session.version && selected != null) {
      await _openRoute(AppRoute.tracking(selected));
    }
  }

  Future<void> _location() async {
    if (_routeOpen) return;
    _routeOpen = true;
    final version = _session.version;
    widget.events.record(
      HomeEventKind.locationSelection,
      HomeEventOutcome.entry,
    );
    final fixture = OnboardingPermissionFixture(switch (widget.scenario) {
      HomePreviewScenario.locationGranted =>
        PermissionPreviewScenario.locationGranted,
      HomePreviewScenario.settingsGranted =>
        PermissionPreviewScenario.settingsGranted,
      _ => PermissionPreviewScenario.locationDenied,
    });
    if (widget.scenario == HomePreviewScenario.lookupFailed) {
      fixture.simulateLookupFailure();
      widget.events.record(
        HomeEventKind.locationSelection,
        HomeEventOutcome.failure,
      );
    }
    final controller = OnboardingPermissionController(
      session: _session,
      read: fixture.read,
      request: fixture.request,
      lookup: fixture.lookup,
    );
    try {
      final result = await _push<OnboardingLocationOutcome>(
        (_) => OnboardingLocationFlow(
          controller: controller,
          locations: HomeFixture.locations,
          initialLocationId:
              _home.location?.id ?? HomeFixture.locations.first.id,
          manualScreenBuilder: (_) => HomeLocationSearchScreen(
            locations: HomeFixture.locations,
            initialLocationId:
                _home.location?.id ?? HomeFixture.locations.first.id,
          ),
          lookupFailureBuilder: (back, retry, manual) =>
              HomeLocationRecoveryScreen(
                outsideCoverage: false,
                onBack: back,
                onPrimary: retry,
                onSecondary: manual,
              ),
          recoveryCopy: (_) => (
            title: 'Location access is off',
            message: 'Choose a service location manually or change your location access in Settings.',
          ),
          openSettings: (_) async =>
              await _push<OnboardingSettingsExit>(
                (context) => OnboardingLocationSettingsScreen(
                  onBack: () =>
                      Navigator.of(context)
                          .pop(OnboardingSettingsExit.returned),
                  onAllow: () {
                    fixture.simulateSettingsAllow();
                    Navigator.of(context).pop(OnboardingSettingsExit.returned);
                  },
                  onManual: () =>
                      Navigator.of(context)
                          .pop(OnboardingSettingsExit.chooseManually),
                ),
              ) ??
              OnboardingSettingsExit.returned,
        ),
      );
      if (!mounted || version != _session.version || result == null) return;
      final place =
          result.manualLocation ??
          (controller.locationAvailable ? HomeFixture.locations.first : null);
      if (place == null) return;
      _home.setLocation(place, sessionVersion: version);
    } finally {
      controller.dispose();
      _routeOpen = false;
    }
    if (mounted && HomeFixture.outsideWorkshopCoverage(_home.location)) {
      await _coverageRecovery();
    }
  }

  Future<void> _coverageRecovery() async {
    if (_routeOpen) return;
    _routeOpen = true;
    final version = _session.version;
    final change = await _push<bool>(
      (context) => HomeLocationRecoveryScreen(
        outsideCoverage: true,
        onBack: () => Navigator.of(context).pop(),
        onPrimary: () => Navigator.of(context).pop(true),
        onSecondary: () => Navigator.of(context).pop(false),
      ),
    );
    _routeOpen = false;
    if (!mounted || version != _session.version) return;
    if (change == true) {
      _routeOpen = true;
      final selected = await _push<OnboardingManualLocation>(
        (_) => HomeLocationSearchScreen(
          locations: HomeFixture.locations,
          initialLocationId: _home.location?.id,
        ),
      );
      _routeOpen = false;
      if (!mounted || version != _session.version || selected == null) return;
      _home.setLocation(selected, sessionVersion: version);
      if (HomeFixture.outsideWorkshopCoverage(selected)) {
        await _coverageRecovery();
      }
    } else if (change == false) {
      _home.selectCategory(HomeCategory.roadside);
    }
  }

  Future<void> _help() async {
    if (_routeOpen) return;
    widget.events.record(
      HomeEventKind.urgentCallSelected,
      HomeEventOutcome.entry,
    );
    _routeOpen = true;
    try {
      await _push<void>(
        (context) => _PreviewPage(
          title: 'Call Bateriku',
          children: [
            Text(
              'Call Bateriku for roadside support',
              style: BaterikuTypography.headingCompact.toTextStyle(),
            ),
            const Text(
              'The support number is awaiting approval. Calling is unavailable in this fixture.',
            ),
            const BaterikuButton(label: 'Copy number', onPressed: null),
            BaterikuButton(
              label: 'Go back',
              variant: ButtonVariant.secondary,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      );
    } finally {
      _routeOpen = false;
    }
  }

  Future<void> _partner(HomePartnerOffer offer) async {
    if (_routeOpen || !_fixture.partnerOffers.contains(offer)) return;
    _routeOpen = true;
    final bHero = offer.partner == HomePartner.bHero;
    widget.events.record(
      HomeEventKind.partnerDestinationOpened,
      HomeEventOutcome.entry,
    );
    try {
      await _push<void>(
        (context) => _PreviewPage(
          title: bHero ? 'Open recruitment page' : 'Visit Woksop',
          children: [
            Text(
              'You’re leaving the app',
              style: BaterikuTypography.headingCompact.toTextStyle(),
            ),
            Text(
              bHero
                  ? 'Continue to the approved BHero recruitment page to learn more.'
                  : 'Visit our website',
            ),
            const Text('Development fixture · no external website will open.'),
            BaterikuButton(
              label: 'Continue',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (context) => _PreviewPage(
                    title: 'Development fixture destination',
                    children: [
                      Text(offer.partner.name),
                      Text(offer.destination.toString()),
                      BaterikuButton(
                        label: 'Go back',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            BaterikuButton(
              label: 'Cancel',
              variant: ButtonVariant.secondary,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      );
    } finally {
      _routeOpen = false;
    }
  }

  Future<void> _branch(HomeBranch branch) async {
    if (_routeOpen || !_fixture.branches.contains(branch)) return;
    widget.events.record(HomeEventKind.branchOpened, HomeEventOutcome.success);
    _routeOpen = true;
    try {
      await _push<void>(
        (context) => HomeGarageDetailsScreen(
          branch: branch,
          onBook: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (context) => _PreviewPage(
                title: 'Development fixture destination',
                children: [
                  Text('Book service · ${branch.name}'),
                  Text('Branch reference: ${branch.id}'),
                  BaterikuButton(
                    label: 'Go back',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
          ),
          // Direction and call remain disabled until verified owner data is configured.
        ),
      );
    } finally {
      _routeOpen = false;
    }
  }

  Future<void> _reminder(HomeVehicle vehicle) async {
    if (_routeOpen ||
        _home.vehicles.state.currentData == null ||
        _home.vehicle?.id != vehicle.id) {
      return;
    }
    widget.events.record(HomeEventKind.reminderOpened, HomeEventOutcome.entry);
    await _openRoute(AppRoute.garage(vehicleId: vehicle.id));
  }

  Future<bool> _authenticateGarageDraft(NavigationEntry origin) async {
    if (_session.accountId != null) return true;
    if (_navigation.current.id != origin.id) return false;
    final outcome = await _navigation.open(
      const AppRoute.addVehicle(),
      returnFocus: 'garageDraft',
    );
    final attempt = _protected.activeAttempt;
    if (!mounted ||
        outcome != NavigationOutcome.signInRequired ||
        attempt == null) {
      return false;
    }
    final account = await _accountAuth(confirmation: false);
    if (!mounted) return false;
    if (account == null) {
      _protected.cancel(attempt);
      return false;
    }
    final result = await _protected.confirm(attempt, account);
    if (!mounted ||
        result != NavigationOutcome.opened ||
        _navigation.current.route.destination != AppDestination.addVehicle) {
      return false;
    }
    _navigation.pageRemoved(_navigation.current.id);
    await _garage.load();
    return mounted && _session.accountId == account;
  }

  Widget _dashboard() => HomeDashboardScreen(
    controller: _home,
    showBottomNavigation: false,
    onLocation: _location,
    onVehicle: _vehicle,
    onHelp: _help,
    onNotifications: () => _openRoute(const AppRoute.notifications()),
    onService: _service,
    onDestination: _destination,
    onBooking: (record) => _openRoute(AppRoute.tracking(record)),
    onActiveBookings: _bookings,
    partnerOffers: _fixture.partnerOffers,
    branches: _fixture.branches,
    onPartner: _partner,
    onBranch: _branch,
    onReminder: _reminder,
  );

  Widget _primaryShell() => PrimaryNavigationShell(
    controller: _navigation,
    onSelected: _destination,
    onBack: _backFromPrimary,
    buildPage: (context, entry) =>
        entry.route.destination == AppDestination.home
        ? _dashboard()
        : _destinationPage(
            context,
            entry,
            _session.version,
            inPrimaryShell: true,
          ),
  );

  @override
  Widget build(BuildContext context) {
    if (_expired) {
      return OnboardingSessionExpiredScreen(
        onSignIn: () =>
            _openRoute(_expiredDestination ?? const AppRoute.signIn()),
        onContinueAsGuest: () => setState(() {
          _expired = false;
          _expiredDestination = null;
        }),
      );
    }
    if (_showHome) return _primaryShell();
    return OnboardingEntry(
      controller: _entry,
      buildSignedInHome: (_) => _primaryShell(),
      openAuth: _welcomeAuth,
    );
  }

  @override
  void dispose() {
    _garage.dispose();
    _account.dispose();
    _home.dispose();
    _entry.dispose();
    _navigation.dispose();
    _session.removeListener(_fixture.clearNotificationRead);
    _session.removeListener(_accountFixture.clearReadCounts);
    _session.dispose();
    _fixture.dispose();
    super.dispose();
  }
}

/// The following pages present Home's fixture handoffs/recovery. They
/// use the shared components without claiming downstream feature delivery.
class _PreviewPage extends StatelessWidget {
  const _PreviewPage({
    required this.title,
    required this.children,
    this.onBack,
  });
  final String title;
  final List<Widget> children;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: BaterikuSemanticColors.surfaceCanvas,
    body: SafeArea(
      child: Column(
        children: [
          OnboardingProtectedHeader(
            title: title,
            onBack: onBack ?? () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(BaterikuSpace.space16),
              children: [
                for (final child in children)
                  Padding(
                    padding: const EdgeInsets.only(
                      bottom: BaterikuSpace.space16,
                    ),
                    child: child,
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _DestinationHandoff extends StatelessWidget {
  const _DestinationHandoff({
    required this.route,
    this.returnToOrigin = false,
    this.newServiceLocation,
    this.onConfirmBooking,
    this.onBack,
  });
  final AppRoute route;
  final bool returnToOrigin;
  final VoidCallback? onConfirmBooking, onBack;
  final String? newServiceLocation;

  @override
  Widget build(BuildContext context) {
    final title = switch (route.destination) {
      AppDestination.batteryPurchase => 'Battery Purchase',
      AppDestination.marketplace => 'Marketplace',
      AppDestination.garage => 'My Garage',
      AppDestination.addVehicle => 'Add vehicle',
      AppDestination.account => 'Account',
      AppDestination.rewards => 'Rewards',
      AppDestination.receipt => 'Booking receipt',
      AppDestination.notifications => 'Your notifications',
      AppDestination.tracking => 'Track booking',
      AppDestination.ordersAndBookings => 'Orders and bookings',
      _ => 'Destination unavailable',
    };
    return _PreviewPage(
      title: title,
      onBack: onBack,
      children: [
        const Text('Development fixture destination'),
        if (route.record case final record?)
          Text('Record: ${record.id} · ${record.fulfilment.name}'),
        if (route.draft?.vehicleId case final vehicle?)
          Text('New-service vehicle: $vehicle'),
        if (newServiceLocation case final place?)
          Text('New-service location: $place'),
        if (onConfirmBooking != null)
          BaterikuButton(
            label: 'Confirm fixture booking',
            onPressed: onConfirmBooking,
          ),
        BaterikuButton(
          label: returnToOrigin ? 'Return to origin' : 'Back to Home',
          onPressed: onBack ?? () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

class _RecoveryScreen extends StatefulWidget {
  const _RecoveryScreen({
    required this.title,
    required this.messageTitle,
    required this.message,
    required this.canRetry,
  });

  final String title, messageTitle, message;
  final bool canRetry;

  @override
  State<_RecoveryScreen> createState() => _RecoveryScreenState();
}

class _RecoveryScreenState extends State<_RecoveryScreen> {
  bool _retried = false;

  @override
  Widget build(BuildContext context) => _PreviewPage(
    title: widget.title,
    children: [
      BaterikuFeedbackState(
        variant: BaterikuFeedbackVariant.error,
        title: widget.messageTitle,
        message: widget.message,
        liveRegion: true,
      ),
      if (_retried)
        Semantics(
          liveRegion: true,
          child: Text(
            'Retry completed · service remains unavailable in this fixture.',
          ),
        ),
      if (widget.canRetry)
        BaterikuButton(
          label: 'Try again',
          onPressed: () => setState(() => _retried = true),
        ),
      BaterikuButton(
        label: 'Go back',
        variant: ButtonVariant.secondary,
        onPressed: () => Navigator.of(context).pop(),
      ),
    ],
  );
}

class _VehicleChooser extends StatelessWidget {
  const _VehicleChooser({required this.vehicles, required this.selectedId});
  static const viewAll = 'fixture-view-all';
  final List<HomeVehicle> vehicles;
  final String? selectedId;

  @override
  Widget build(BuildContext context) => _PreviewPage(
    title: 'Select your vehicle',
    children: [
      for (final vehicle in vehicles)
        Semantics(
          selected: selectedId == vehicle.id,
          child: BaterikuButton(
            label: vehicle.title,
            variant: selectedId == vehicle.id
                ? ButtonVariant.primary
                : ButtonVariant.secondary,
            onPressed: () => Navigator.of(context).pop(vehicle.id),
          ),
        ),
      BaterikuButton(
        label: 'View all vehicles',
        variant: ButtonVariant.secondary,
        onPressed: () => Navigator.of(context).pop(viewAll),
      ),
    ],
  );
}

class _ActiveBookings extends StatelessWidget {
  const _ActiveBookings({required this.bookings});
  final List<HomeBooking> bookings;

  @override
  Widget build(BuildContext context) => _PreviewPage(
    title: 'Active bookings',
    children: [
      for (final booking in bookings)
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: BaterikuSpace.space8,
          children: [
            Text(
              booking.title,
              style: BaterikuTypography.labelAction.toTextStyle(),
            ),
            Text('${booking.reference.id} · ${booking.status}'),
            Text(booking.location),
            BaterikuButton(
              label: 'Track booking',
              variant: ButtonVariant.secondary,
              onPressed: () => Navigator.of(context).pop(booking.reference),
            ),
          ],
        ),
    ],
  );
}

/// Debug-only scenario actions. No approved customer Account settings design
/// has been provided, so these controls are never part of its normal layout.
class _AccountQaControls extends StatelessWidget {
  const _AccountQaControls({
    required this.onSignOut,
    required this.onSwitchAccount,
    required this.onExpire,
    required this.onHistory,
    required this.onRewards,
    required this.onNotifications,
  });

  final VoidCallback onSignOut, onSwitchAccount, onExpire;
  final VoidCallback onHistory, onRewards, onNotifications;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: BaterikuSpace.space8,
    children: [
      const Text('Internal fixture QA'),
      BaterikuButton(label: 'Open protected history', onPressed: onHistory),
      BaterikuButton(label: 'Open protected Rewards', onPressed: onRewards),
      BaterikuButton(
        label: 'Open protected Notifications',
        onPressed: onNotifications,
      ),
      BaterikuButton(
        label: 'Fixture sign out',
        onPressed: onSignOut,
        variant: ButtonVariant.secondary,
      ),
      BaterikuButton(
        label: 'Fixture switch account',
        onPressed: onSwitchAccount,
        variant: ButtonVariant.secondary,
      ),
      BaterikuButton(
        label: 'Fixture session expiry',
        onPressed: onExpire,
        variant: ButtonVariant.secondary,
      ),
    ],
  );
}
