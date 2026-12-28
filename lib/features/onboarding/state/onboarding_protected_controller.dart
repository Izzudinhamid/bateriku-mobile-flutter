import '../../../app/navigation/app_navigation_controller.dart';
import '../../../app/navigation/app_route.dart';
import '../../../app/state/confirmed_session.dart';

/// Identifies one local sign-in entry and the session in which it began.
/// This is a UI correlation key, not an authentication credential.
typedef ProtectedAuthAttempt = ({int entryId, int sessionVersion});

/// Connects acknowledged authentication to the existing route coordinator.
/// The coordinator owns the single pending intent, including its origin.
/// Auth and the destination owner supply confirmation and authorization.
class OnboardingProtectedController {
  OnboardingProtectedController({
    required this.navigation,
    required this.session,
  });

  final AppNavigationController navigation;
  final ConfirmedSession session;

  ProtectedAuthAttempt? get activeAttempt =>
      navigation.current.route.destination == AppDestination.signIn &&
          session.accountId == null &&
          navigation.accountId == null
      ? (entryId: navigation.current.id, sessionVersion: session.version)
      : null;

  bool _isActive(ProtectedAuthAttempt attempt) => activeAttempt == attempt;

  Future<NavigationOutcome> confirm(
    ProtectedAuthAttempt attempt,
    String accountId,
  ) async {
    if (!_isActive(attempt) || accountId.trim().isEmpty) {
      return NavigationOutcome.ignored;
    }
    // The router consumes the sign-in entry before starting any asynchronous
    // record check. A duplicate callback therefore cannot complete it again.
    final result = navigation.completeSignIn(
      accountId,
      expectedEntryId: attempt.entryId,
    );
    if (session.version == attempt.sessionVersion &&
        navigation.accountId == accountId) {
      session.replace(accountId);
    }
    final outcome = await result;
    return navigation.accountId == accountId &&
            session.version == attempt.sessionVersion + 1
        ? outcome
        : NavigationOutcome.ignored;
  }

  bool cancel(ProtectedAuthAttempt attempt) =>
      _isActive(attempt) && navigation.back();

  /// Invalidate both routing and data scopes. Only the router's public Home
  /// category survives; private records and pending intents are discarded.
  void replaceSession(String? confirmedAccountId) {
    session.replace(confirmedAccountId);
    navigation.replaceSession(confirmedAccountId);
  }

  void expireSession() => replaceSession(null);
}
