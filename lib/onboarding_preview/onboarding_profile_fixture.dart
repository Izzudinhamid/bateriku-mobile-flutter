import 'dart:async';

import '../app/state/confirmed_session.dart';
import '../app/state/submission_state.dart';
import '../features/onboarding/state/onboarding_profile_controller.dart';
import '../features/onboarding/state/onboarding_funnel.dart';

enum ProfilePreviewScenario {
  standard('Profile · Default'),
  filled('Profile · Filled'),
  invalidEmail('Profile · Invalid email'),
  saveRetry('Profile · Save fails, then retry'),
  saveLoading('Profile · Save loading'),
  uncertain('Profile · Check unknown save'),
  timeout('Profile · Simulated timeout'),
  denied('Profile · Verification unavailable');

  const ProfilePreviewScenario(this.label);
  final String label;
}

/// Development-only validator and provider. The examples live entirely in
/// the internal preview and use a reserved email domain.
class OnboardingProfileFixture {
  OnboardingProfileFixture({this.scenario = ProfilePreviewScenario.standard});

  static const sampleName = 'Demo Customer';
  static const sampleEmail = 'demo@example.test';
  static const accountId = 'fixture-new-account-01';
  final ProfilePreviewScenario scenario;
  int saveCalls = 0;
  int reconcileCalls = 0;
  ProfileSaveAttempt? _uncertainAttempt;
  Completer<SubmissionOutcome<ProfileCreated>>? _pending;

  ProfileDraft get initialDraft => switch (scenario) {
    ProfilePreviewScenario.standard => (name: '', email: ''),
    ProfilePreviewScenario.invalidEmail => (name: sampleName, email: 'demo@'),
    _ => (name: sampleName, email: sampleEmail),
  };

  // Simple illustrative fixture syntax. Auth owns production validation,
  // normalization, length/character rules and uniqueness.
  static ProfileValidation validate(ProfileDraft draft) => (
    nameError: draft.name.trim().isEmpty ? 'Enter your name.' : null,
    emailError: RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(draft.email)
        ? null
        : 'Enter a valid email address.',
  );

  OnboardingProfileController createController({
    required String verifiedChallengeId,
    required ConfirmedSession session,
    OnboardingFunnel funnel = const OnboardingFunnel(),
  }) => OnboardingProfileController(
    verifiedChallengeId: verifiedChallengeId,
    session: session,
    validate: validate,
    save: _save,
    reconcile: _reconcile,
    initialDraft: initialDraft,
    funnel: funnel,
  );

  Future<SubmissionOutcome<ProfileCreated>> _save(
    ProfileSaveAttempt attempt,
  ) async {
    saveCalls++;
    if (scenario == ProfilePreviewScenario.saveLoading) {
      _pending = Completer();
      return _pending!.future;
    }
    if (scenario == ProfilePreviewScenario.saveRetry && saveCalls == 1) {
      return const SubmissionRetryAllowed();
    }
    if ((scenario == ProfilePreviewScenario.uncertain ||
            scenario == ProfilePreviewScenario.timeout) &&
        saveCalls == 1) {
      _uncertainAttempt = attempt;
      if (scenario == ProfilePreviewScenario.timeout) {
        throw TimeoutException('Fixture timeout');
      }
      return const SubmissionUncertain();
    }
    if (scenario == ProfilePreviewScenario.denied) {
      return const SubmissionDenied();
    }
    return _confirmed(attempt);
  }

  Future<SubmissionOutcome<ProfileCreated>> _reconcile(
    ProfileSaveAttempt attempt,
  ) async {
    reconcileCalls++;
    if (attempt != _uncertainAttempt) return const SubmissionUncertain();
    _uncertainAttempt = null;
    return _confirmed(attempt);
  }

  SubmissionConfirmed<ProfileCreated> _confirmed(ProfileSaveAttempt attempt) =>
      SubmissionConfirmed(
        ProfileCreated(
          verifiedChallengeId: attempt.verifiedChallengeId,
          accountId: accountId,
        ),
      );

  bool cancelPending() {
    final pending = _pending;
    if (pending != null && !pending.isCompleted) {
      pending.complete(const SubmissionUncertain());
      return true;
    }
    return _uncertainAttempt != null;
  }
}
