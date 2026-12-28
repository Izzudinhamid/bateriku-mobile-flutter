import 'package:flutter/foundation.dart';

import '../../../app/navigation/app_navigation_controller.dart';
import '../../../app/state/confirmed_session.dart';
import '../../../app/state/screen_data.dart';
import 'onboarding_protected_controller.dart';

/// Local, normalized outcomes. An Auth adapter must confirm these outcomes.
sealed class OnboardingSession {
  const OnboardingSession();
}

final class SignedOutSession extends OnboardingSession {
  const SignedOutSession({required this.showWalkthrough});
  final bool showWalkthrough;
}

final class ExpiredSession extends OnboardingSession {
  const ExpiredSession();
}

final class ValidSession extends OnboardingSession {
  const ValidSession(this.accountId);
  final String accountId;
}

enum OnboardingEntryPhase {
  splash,
  walkthrough,
  welcome,
  signedInHome,
  recovery,
}

enum OnboardingAuthIntent { createAccount, signIn }

typedef OnboardingSessionReader =
    Future<ReadOutcome<OnboardingSession>> Function();

/// ONB-01 owns entry presentation. The app host owns Auth, route policy and
/// confirmed session identity. The reader supplies the permitted guest path.
class OnboardingEntryController extends ChangeNotifier {
  OnboardingEntryController({
    required OnboardingSessionReader readSession,
    required this.session,
    required this.navigation,
  }) : _read = ScreenDataController<String, OnboardingSession>(
         loader: (_, _) => readSession(),
       ) {
    _read.addListener(_onRead);
  }

  final ConfirmedSession session;
  final AppNavigationController navigation;
  final ScreenDataController<String, OnboardingSession> _read;
  OnboardingEntryPhase _phase = OnboardingEntryPhase.splash;
  int _step = 0;
  bool _hasWalkthrough = false;
  bool _disposed = false;
  int? _readVersion;
  late final _protected = OnboardingProtectedController(
    navigation: navigation,
    session: session,
  );

  ProtectedAuthAttempt? get activeAttempt => _protected.activeAttempt;

  OnboardingEntryPhase get phase => _phase;
  int get step => _step;
  bool get canGoBack =>
      phase == OnboardingEntryPhase.walkthrough && step > 0 ||
      phase == OnboardingEntryPhase.welcome && _hasWalkthrough;

  Future<void> start() {
    _readVersion = session.version;
    return _read.load('entry-session');
  }

  void _onRead() {
    if (_readVersion != session.version) return;
    final state = _read.state;
    if (state.isBusy || state.phase == ReadPhase.initial) {
      _phase = OnboardingEntryPhase.splash;
    } else {
      final result = state.currentData;
      final account =
          result is ValidSession && result.accountId.trim().isNotEmpty
          ? result.accountId
          : null;
      _protected.replaceSession(account);
      _step = 0;
      _hasWalkthrough = result is SignedOutSession && result.showWalkthrough;
      _phase = switch (result) {
        ValidSession() when account != null =>
          OnboardingEntryPhase.signedInHome,
        SignedOutSession() when _hasWalkthrough =>
          OnboardingEntryPhase.walkthrough,
        SignedOutSession() || ExpiredSession() => OnboardingEntryPhase.welcome,
        _ => OnboardingEntryPhase.recovery,
      };
    }
    notifyListeners();
  }

  void next() {
    if (_phase != OnboardingEntryPhase.walkthrough) return;
    if (_step == 2) {
      _phase = OnboardingEntryPhase.welcome;
    } else {
      _step++;
    }
    notifyListeners();
  }

  /// Accept an account only after confirmed returning authentication or new
  /// profile creation. The shared router rechecks any pending protected intent.
  Future<void> completeReturningSignIn(
    String accountId, {
    required ProtectedAuthAttempt attempt,
  }) => completeSignIn(accountId, attempt: attempt);

  Future<void> completeSignIn(
    String accountId, {
    required ProtectedAuthAttempt attempt,
  }) async {
    if (_disposed) return;
    final outcome = await _protected.confirm(attempt, accountId);
    if (_disposed ||
        outcome == NavigationOutcome.ignored ||
        session.version != attempt.sessionVersion + 1 ||
        navigation.accountId != accountId) {
      return;
    }
    _hasWalkthrough = false;
    _phase = OnboardingEntryPhase.signedInHome;
    notifyListeners();
  }

  /// Called by the host for an acknowledged sign-out, switch or renewal.
  /// An older startup resolution must never restore the prior account.
  void replaceSession(String? confirmedAccountId) {
    if (_disposed) return;
    _readVersion = null;
    _read.reset();
    _protected.replaceSession(confirmedAccountId);
    _hasWalkthrough = false;
    _step = 0;
    _phase = session.accountId == null
        ? OnboardingEntryPhase.welcome
        : OnboardingEntryPhase.signedInHome;
    notifyListeners();
  }

  bool back() {
    if (!canGoBack) return false;
    if (_phase == OnboardingEntryPhase.welcome) {
      _phase = OnboardingEntryPhase.walkthrough;
      _step = 2;
    } else {
      _step--;
    }
    notifyListeners();
    return true;
  }

  @override
  void dispose() {
    _disposed = true;
    _read.removeListener(_onRead);
    _read.dispose();
    super.dispose();
  }
}
