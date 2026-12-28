import 'dart:async';

import '../app/navigation/app_navigation_controller.dart';
import '../app/navigation/app_route.dart';
import '../app/state/confirmed_session.dart';
import '../app/state/screen_data.dart';
import '../features/onboarding/state/onboarding_entry_controller.dart';

enum OnboardingPreviewScenario {
  firstLaunch('First launch'),
  splash('Splash (loading)'),
  returningGuest('Returning guest'),
  validSession('Valid session'),
  expiredSession('Expired session'),
  retry('Session lookup fails, then retry'),
  wideWelcome('Wide Welcome reference');

  const OnboardingPreviewScenario(this.label);
  final String label;
}

/// Deterministic test double; no credentials, live authentication or persisted
/// guest policy. For the loading specimen the reader deliberately stays pending.
class OnboardingPreviewFixture {
  OnboardingPreviewFixture(this.scenario) {
    controller = OnboardingEntryController(
      readSession: _read,
      session: session,
      navigation: navigation,
    );
  }

  final OnboardingPreviewScenario scenario;
  final session = ConfirmedSession();
  final navigation = AppNavigationController(
    accessPolicy: (route) => route.destination == AppDestination.home
        ? RouteAccess.public
        : RouteAccess.unavailable,
    resolveRecord: (_, _) async => RecordAccess.unavailable,
  );
  late final OnboardingEntryController controller;
  final _pending = Completer<ReadOutcome<OnboardingSession>>();
  int _calls = 0;

  Future<ReadOutcome<OnboardingSession>> _read() async {
    _calls++;
    return switch (scenario) {
      OnboardingPreviewScenario.splash => await _pending.future,
      OnboardingPreviewScenario.firstLaunch => const ReadValue(
        SignedOutSession(showWalkthrough: true),
      ),
      OnboardingPreviewScenario.validSession => const ReadValue(
        ValidSession('fixture-account-01'),
      ),
      OnboardingPreviewScenario.expiredSession => const ReadValue(
        ExpiredSession(),
      ),
      OnboardingPreviewScenario.retry when _calls == 1 => const ReadFailed(
        ReadFailure.offline,
      ),
      _ => const ReadValue(SignedOutSession(showWalkthrough: false)),
    };
  }

  void dispose() {
    controller.dispose();
    if (!_pending.isCompleted) {
      _pending.complete(const ReadFailed(ReadFailure.unavailable));
    }
    navigation.dispose();
    session.dispose();
  }
}
