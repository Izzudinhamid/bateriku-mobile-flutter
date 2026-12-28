import 'package:flutter/foundation.dart';

import '../../../app/state/confirmed_session.dart';
import '../../../app/state/submission_state.dart';
import 'onboarding_entry_controller.dart';
import 'onboarding_funnel.dart';

/// Country choices and normalization are supplied by the owning Auth adapter.
@immutable
class OnboardingCountry {
  const OnboardingCountry({
    required this.id,
    required this.name,
    required this.dialCode,
    required this.flagAsset,
  });
  final String id;
  final String name;
  final String dialCode;
  final String flagAsset;
}

@immutable
class PhoneValidation {
  const PhoneValidation.empty() : nationalNumber = null, error = null;
  const PhoneValidation.invalid(this.error) : nationalNumber = null;
  const PhoneValidation.valid(this.nationalNumber) : error = null;

  final String? nationalNumber;
  final String? error;
}

typedef PhoneValidator = PhoneValidation Function(
  OnboardingCountry country,
  String input,
);

/// Local normalized destination and intent. Transport fields, supported numbers
/// and server-side attempt identity belong to the future Auth adapter.
typedef PhoneVerificationRequest = ({
  String countryId,
  String dialCode,
  String nationalNumber,
  OnboardingAuthIntent intent,
});

extension PhoneVerificationDisplay on PhoneVerificationRequest {
  String get displayNumber => '$dialCode $nationalNumber';
}

typedef PhoneCodeSender =
    Future<SubmissionOutcome<PhoneVerificationRequest>> Function(
      PhoneVerificationRequest request,
    );

/// Guest phone entry cannot use the authenticated SubmissionController. Reuse
/// its normalized outcomes and phases with a route-owned in-memory guard.
class OnboardingPhoneController extends ChangeNotifier {
  OnboardingPhoneController({
    required List<OnboardingCountry> countries,
    required OnboardingCountry initialCountry,
    required this.intent,
    required PhoneValidator validate,
    required this._send,
    String initialInput = '',
    this._session,
    this._funnel = const OnboardingFunnel(),
  }) : assert(countries.any((country) => country.id == initialCountry.id)),
       countries = List.unmodifiable(countries),
       _country = initialCountry,
       _validate = validate,
       _input = initialInput,
       _validation = validate(initialCountry, initialInput) {
    _session?.addListener(_sessionChanged);
    if (_session?.accountId != null) abandon();
    _funnel.record(OnboardingFunnelStep.phone, OnboardingFunnelAction.entry);
  }

  final List<OnboardingCountry> countries;
  final OnboardingAuthIntent intent;
  final PhoneValidator _validate;
  final PhoneCodeSender _send;
  final ConfirmedSession? _session;
  final OnboardingFunnel _funnel;
  OnboardingCountry _country;
  String _input;
  PhoneValidation _validation;
  SubmissionPhase _phase = SubmissionPhase.initial;
  PhoneVerificationRequest? _attempt;
  bool _closed = false;

  OnboardingCountry get country => _country;
  String get input => _input;
  String? get error => _validation.error;
  SubmissionPhase get phase => _phase;
  bool get isBusy => phase == SubmissionPhase.submitting;
  bool get isClosed => _closed;
  bool get canEdit =>
      !_closed &&
      !isBusy &&
      phase != SubmissionPhase.uncertain &&
      phase != SubmissionPhase.unauthorized;
  PhoneVerificationRequest? get confirmedRequest =>
      phase == SubmissionPhase.confirmed ? _attempt : null;
  bool get canContinue => canSubmit || (canEdit && confirmedRequest != null);
  bool get canSubmit =>
      canEdit &&
      _validation.nationalNumber?.isNotEmpty == true &&
      (phase == SubmissionPhase.initial ||
          phase == SubmissionPhase.retryAllowed);

  void changeNumber(String input) {
    if (!canEdit || input == _input) return;
    _input = input;
    _resetValidation();
  }

  void selectCountry(String id) {
    if (!canEdit || id == _country.id) return;
    final selected = countries.where((country) => country.id == id).firstOrNull;
    if (selected == null) return;
    _country = selected;
    _resetValidation();
  }

  void _resetValidation() {
    final wasInvalid = _validation.error != null;
    _validation = _validate(_country, _input);
    if (!wasInvalid && _validation.error != null) {
      _funnel.record(
        OnboardingFunnelStep.phone,
        OnboardingFunnelAction.validationFailure,
        OnboardingFunnelStatus.invalidInput,
      );
    }
    _attempt = null;
    _phase = SubmissionPhase.initial;
    notifyListeners();
  }

  Future<PhoneVerificationRequest?> submit() async {
    if (!canSubmit) return null;
    final request = _attempt ??= (
      countryId: _country.id,
      dialCode: _country.dialCode,
      nationalNumber: _validation.nationalNumber!,
      intent: intent,
    );
    _phase = SubmissionPhase.submitting;
    _funnel.record(OnboardingFunnelStep.phone, OnboardingFunnelAction.submit);
    notifyListeners();
    if (_closed) return null;
    final SubmissionOutcome<PhoneVerificationRequest> result;
    try {
      result = await _send(request);
    } on Object {
      if (!_closed) {
        _phase = SubmissionPhase.uncertain;
        _recordOutcome();
        notifyListeners();
      }
      return null;
    }
    if (_closed) return null;
    _phase = switch (result) {
      SubmissionConfirmed(:final value) when value == request =>
        SubmissionPhase.confirmed,
      SubmissionRetryAllowed() => SubmissionPhase.retryAllowed,
      SubmissionDenied() => SubmissionPhase.unauthorized,
      _ => SubmissionPhase.uncertain,
    };
    if (_phase == SubmissionPhase.unauthorized) {
      _input = '';
      _validation = const PhoneValidation.empty();
      _attempt = null;
    }
    _recordOutcome();
    notifyListeners();
    return !_closed && _phase == SubmissionPhase.confirmed ? request : null;
  }

  void _recordOutcome() {
    if (_phase == SubmissionPhase.confirmed) {
      _funnel.record(
        OnboardingFunnelStep.phone,
        OnboardingFunnelAction.confirmed,
      );
    } else {
      _funnel.record(
        OnboardingFunnelStep.phone,
        OnboardingFunnelAction.recovery,
        switch (_phase) {
          SubmissionPhase.retryAllowed => OnboardingFunnelStatus.retryAllowed,
          SubmissionPhase.unauthorized => OnboardingFunnelStatus.unauthorized,
          _ => OnboardingFunnelStatus.uncertain,
        },
      );
    }
  }

  /// Cancelled routes and session replacement invalidate outstanding sends
  /// immediately, even while a dismissal animation is still running.
  void abandon() {
    _closed = true;
    _input = '';
    _validation = const PhoneValidation.empty();
    _attempt = null;
    _phase = SubmissionPhase.unauthorized;
  }

  void _sessionChanged() {
    abandon();
    notifyListeners();
  }

  @override
  void dispose() {
    abandon();
    _session?.removeListener(_sessionChanged);
    super.dispose();
  }
}
