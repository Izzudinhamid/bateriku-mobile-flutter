import 'dart:async';

import '../app/navigation/app_navigation_controller.dart';
import '../app/navigation/app_route.dart';
import '../app/state/confirmed_session.dart';
import '../app/state/screen_data.dart';
import '../features/onboarding/state/onboarding_protected_controller.dart';

enum SessionPreviewScenario {
  signOut('Customer A signs out'),
  signIn('Customer B signs in'),
  clearPrivate('Previous private state is cleared'),
  stale('Previous-session responses are rejected'),
  renewal('Same-account session renewal');

  const SessionPreviewScenario(this.label);
  final String label;
}

enum FixturePrivateSection { vehicles, orders, points, notifications }

/// Independent account-scoped reads exercise the actual UI-11 boundary.
/// Queued replies are completed explicitly, with no wall-clock policy.
class OnboardingSessionFixture {
  OnboardingSessionFixture() {
    for (final section in FixturePrivateSection.values) {
      sections[section] = ScreenDataController(
        session: session,
        retainOnError: true,
        allowOfflineRetention: true,
        loader: _read,
      );
    }
  }

  static const accountA = 'fixture-account-a';
  static const accountB = 'fixture-account-b';
  final session = ConfirmedSession(accountId: accountA);
  late final navigation = AppNavigationController(
    initialAccountId: session.accountId,
    accessPolicy: (route) =>
        route.destination == AppDestination.home ||
            route.destination == AppDestination.signIn
        ? RouteAccess.public
        : RouteAccess.signInRequired,
    authorizeAction: (_, account) => account == accountA || account == accountB,
    resolveRecord: (_, _) async => RecordAccess.unavailable,
  );
  late final coordinator = OnboardingProtectedController(
    session: session,
    navigation: navigation,
  );
  final sections =
      <
        FixturePrivateSection,
        ScreenDataController<FixturePrivateSection, String>
      >{};
  final _delayed = <(Completer<ReadOutcome<String>>, String)>[];
  bool _defer = false;

  String get customer => switch (session.accountId) {
    accountA => 'Customer A',
    accountB => 'Customer B',
    _ => 'Signed out',
  };
  int get pendingReplies => _delayed.length;

  Future<ReadOutcome<String>> _read(
    FixturePrivateSection key,
    String? account,
  ) {
    if (account != accountA && account != accountB) {
      return Future.value(const ReadFailed(ReadFailure.unauthorized));
    }
    final value = '${account == accountA ? 'A' : 'B'} · ${key.name} fixture';
    if (!_defer) return Future.value(ReadValue(value));
    final completer = Completer<ReadOutcome<String>>();
    _delayed.add((completer, value));
    return completer.future;
  }

  Future<void> load({bool delayed = false}) {
    _defer = delayed;
    final requests = [
      for (final entry in sections.entries) entry.value.load(entry.key),
    ];
    _defer = false;
    if (session.accountId != null) {
      navigation.updateHomeContext((
        category: HomeCategory.essential,
        vehicleId: '${session.accountId}-vehicle',
        activeBooking: (
          id: '${session.accountId}-order',
          fulfilment: FulfilmentContext.roadsideBattery,
        ),
      ));
    }
    return Future.wait(requests);
  }

  void replace(String? confirmedAccountId) =>
      coordinator.replaceSession(confirmedAccountId);

  void completeDelayed() {
    final replies = List.of(_delayed);
    _delayed.clear();
    for (final (completer, value) in replies) {
      completer.complete(ReadValue(value));
    }
  }

  void dispose() {
    for (final controller in sections.values) {
      controller.dispose();
    }
    completeDelayed();
    navigation.dispose();
    session.dispose();
  }
}
