import 'package:flutter/foundation.dart';

import '../../../app/state/confirmed_session.dart';
import '../../../app/state/submission_state.dart';
import 'onboarding_funnel.dart';

typedef ProfileDraft = ({String name, String email});
typedef ProfileValidation = ({String? nameError, String? emailError});
typedef ProfileValidator = ProfileValidation Function(ProfileDraft draft);

/// An in-memory attempt tied to an acknowledged OTP challenge. The Auth
/// adapter owns the actual authorization and durable transaction identity.
@immutable
class ProfileSaveAttempt {
  const ProfileSaveAttempt({
    required this.verifiedChallengeId,
    required this.draft,
  });

  final String verifiedChallengeId;
  final ProfileDraft draft;
}

@immutable
class ProfileCreated {
  const ProfileCreated({
    required this.verifiedChallengeId,
    required this.accountId,
  });

  final String verifiedChallengeId;
  final String accountId;
}

typedef ProfileSaveAction = Future<SubmissionOutcome<ProfileCreated>> Function(
  ProfileSaveAttempt,
);

/// Profile creation precedes a confirmed account session. Reuse UI-11's
/// normalized outcomes, while guarding the verified challenge and guest
/// session boundary locally. No transport validation or account policy lives
/// in this controller.
class OnboardingProfileController extends ChangeNotifier {
  OnboardingProfileController({
    required String verifiedChallengeId,
    required ConfirmedSession session,
    required this._validate,
    required this._save,
    required this._reconcile,
    ProfileDraft initialDraft = (name: '', email: ''),
    this._funnel = const OnboardingFunnel(),
  }) : _session = session,
       _verifiedChallengeId = verifiedChallengeId,
       _draft = initialDraft {
    _nameTouched = initialDraft.name.isNotEmpty;
    _emailTouched = initialDraft.email.isNotEmpty;
    _emailRecovery = emailError != null;
    if (verifiedChallengeId.trim().isEmpty || session.accountId != null) {
      _invalidate();
    }
    _session.addListener(_sessionChanged);
    _funnel.record(OnboardingFunnelStep.profile, OnboardingFunnelAction.entry);
  }

  String? _verifiedChallengeId;
  String? get verifiedChallengeId => _verifiedChallengeId;
  final ConfirmedSession _session;
  final OnboardingFunnel _funnel;
  final ProfileValidator _validate;
  final ProfileSaveAction _save;
  final ProfileSaveAction _reconcile;
  ProfileDraft _draft;
  ProfileSaveAttempt? _attempt;
  SubmissionPhase _phase = SubmissionPhase.initial;
  bool _closed = false;
  bool _nameTouched = false;
  bool _emailTouched = false;
  bool _emailRecovery = false;
  bool _saveFailure = false;

  ProfileDraft get draft => _draft;
  SubmissionPhase get phase => _phase;
  bool get isBusy =>
      phase == SubmissionPhase.submitting ||
      phase == SubmissionPhase.reconciling;
  bool get canEdit =>
      !_closed &&
      (phase == SubmissionPhase.initial ||
          phase == SubmissionPhase.retryAllowed);
  ProfileValidation get _validation => _validate(draft);
  String? get nameError => _nameTouched ? _validation.nameError : null;
  String? get emailError => _emailTouched ? _validation.emailError : null;
  bool get emailRecovery => _emailRecovery && emailError != null;
  bool get saveFailure => _saveFailure;
  bool get uncertain =>
      phase == SubmissionPhase.uncertain ||
      phase == SubmissionPhase.reconciling;
  bool get unavailable => phase == SubmissionPhase.unauthorized;
  bool get canSubmit =>
      canEdit &&
      draft.name.trim().isNotEmpty &&
      draft.email.trim().isNotEmpty &&
      _validation.nameError == null &&
      _validation.emailError == null;
  bool get canReconcile =>
      !_closed && phase == SubmissionPhase.uncertain && _attempt != null;

  void updateName(String value) {
    if (!canEdit) return;
    _nameTouched = true;
    _updateDraft((name: value, email: draft.email));
  }

  void updateEmail(String value) {
    if (!canEdit) return;
    _emailTouched = true;
    _updateDraft((name: draft.name, email: value));
  }

  void _updateDraft(ProfileDraft value) {
    final wasInvalid = nameError != null || emailError != null;
    if (draft != value) {
      _draft = value;
      // Editing after an explicitly retryable failure starts a new local
      // attempt. Unknown outcomes cannot be edited or resubmitted.
      _attempt = null;
      _phase = SubmissionPhase.initial;
      _saveFailure = false;
    }
    if (emailError == null) _emailRecovery = false;
    if (!wasInvalid && (nameError != null || emailError != null)) {
      _funnel.record(
        OnboardingFunnelStep.profile,
        OnboardingFunnelAction.validationFailure,
        OnboardingFunnelStatus.invalidInput,
      );
    }
    notifyListeners();
  }

  void showEmailRecovery() {
    if (!canEdit) return;
    _emailTouched = true;
    _emailRecovery = emailError != null;
    if (_emailRecovery) {
      _funnel.record(
        OnboardingFunnelStep.profile,
        OnboardingFunnelAction.validationFailure,
        OnboardingFunnelStatus.invalidInput,
      );
    }
    notifyListeners();
  }

  void editProfile() {
    if (!canEdit) return;
    _emailRecovery = false;
    _saveFailure = false;
    _phase = SubmissionPhase.initial;
    notifyListeners();
  }

  Future<ProfileCreated?> submit() async {
    if (!canSubmit) return null;
    final attempt = _attempt ??= ProfileSaveAttempt(
      verifiedChallengeId: _verifiedChallengeId!,
      draft: draft,
    );
    return _perform(_save, attempt, SubmissionPhase.submitting);
  }

  Future<ProfileCreated?> reconcile() async {
    if (!canReconcile) return null;
    return _perform(_reconcile, _attempt!, SubmissionPhase.reconciling);
  }

  Future<ProfileCreated?> _perform(
    ProfileSaveAction action,
    ProfileSaveAttempt attempt,
    SubmissionPhase pending,
  ) async {
    _phase = pending;
    _funnel.record(OnboardingFunnelStep.profile, OnboardingFunnelAction.submit);
    notifyListeners();
    if (_closed) return null;
    SubmissionOutcome<ProfileCreated> result;
    try {
      result = await action(attempt);
    } on Object {
      result = const SubmissionUncertain();
    }
    if (_closed || _attempt != attempt) return null;
    switch (result) {
      case SubmissionConfirmed(:final value)
          when value.verifiedChallengeId == verifiedChallengeId &&
              value.accountId.trim().isNotEmpty:
        _phase = SubmissionPhase.confirmed;
        _saveFailure = false;
        _funnel.record(
          OnboardingFunnelStep.profile,
          OnboardingFunnelAction.confirmed,
        );
        notifyListeners();
        return _closed ? null : value;
      case SubmissionRetryAllowed():
        _phase = SubmissionPhase.retryAllowed;
        _saveFailure = true;
      case SubmissionDenied():
        _invalidate();
      default:
        // An exception or a mismatched acknowledgement cannot authorize a
        // second write or establish the customer's account.
        _phase = SubmissionPhase.uncertain;
        _saveFailure = false;
    }
    _funnel.record(
      OnboardingFunnelStep.profile,
      OnboardingFunnelAction.recovery,
      switch (_phase) {
        SubmissionPhase.retryAllowed => OnboardingFunnelStatus.retryAllowed,
        SubmissionPhase.unauthorized => OnboardingFunnelStatus.unauthorized,
        _ => OnboardingFunnelStatus.uncertain,
      },
    );
    notifyListeners();
    return null;
  }

  void _invalidate() {
    _closed = true;
    _verifiedChallengeId = null;
    _draft = (name: '', email: '');
    _attempt = null;
    _phase = SubmissionPhase.unauthorized;
    _saveFailure = false;
    _emailRecovery = false;
    _nameTouched = false;
    _emailTouched = false;
  }

  void _sessionChanged() {
    _invalidate();
    notifyListeners();
  }

  void abandon() => _invalidate();

  @override
  void dispose() {
    _invalidate();
    _session.removeListener(_sessionChanged);
    super.dispose();
  }
}
