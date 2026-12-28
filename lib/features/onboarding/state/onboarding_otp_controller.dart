import 'package:flutter/foundation.dart';

import '../../../app/state/confirmed_session.dart';
import '../../../app/state/submission_state.dart';
import 'onboarding_funnel.dart';
import 'onboarding_phone_controller.dart';

/// Local challenge presentation supplied by the owning Auth adapter. IDs,
/// eligibility and code length are opaque inputs, independent of transport.
@immutable
class OnboardingOtpChallenge {
  const OnboardingOtpChallenge({
    required this.id,
    required this.request,
    required this.codeLength,
    required this.resendAvailableAt,
    this.initialPhase = OnboardingOtpPhase.entry,
  });

  final String id;
  final PhoneVerificationRequest request;
  final int codeLength;
  final DateTime? resendAvailableAt;
  final OnboardingOtpPhase initialPhase;
}

enum OnboardingOtpPhase {
  entry,
  verifying,
  incorrect,
  expired,
  deliveryFailed,
  locked,
  resending,
  unavailable,
  verified,
}

/// Only a confirmed provider outcome determines the customer destination.
sealed class OtpVerifiedCustomer {
  const OtpVerifiedCustomer();
}

final class OtpNewCustomer extends OtpVerifiedCustomer {
  const OtpNewCustomer();
}

final class OtpReturningCustomer extends OtpVerifiedCustomer {
  const OtpReturningCustomer(this.accountId);
  final String accountId;
}

sealed class OtpVerificationOutcome {
  const OtpVerificationOutcome();
}

final class OtpVerificationConfirmed extends OtpVerificationOutcome {
  const OtpVerificationConfirmed(this.customer);
  final OtpVerifiedCustomer customer;
}

final class OtpVerificationRejected extends OtpVerificationOutcome {
  const OtpVerificationRejected(this.phase, {required this.resendAvailableAt})
    : assert(
        phase == OnboardingOtpPhase.incorrect ||
            phase == OnboardingOtpPhase.expired ||
            phase == OnboardingOtpPhase.locked ||
            phase == OnboardingOtpPhase.unavailable,
      );
  final OnboardingOtpPhase phase;
  final DateTime? resendAvailableAt;
}

typedef OtpVerifier = Future<OtpVerificationOutcome> Function(
  OnboardingOtpChallenge challenge,
  String code,
);

/// The shared submission outcome plus eligibility explicitly supplied by Auth
/// for a rejected resend. A null retry time leaves the action unavailable.
@immutable
class OtpResendResult {
  const OtpResendResult(
    this.outcome, {
    this.retryAvailableAt,
    this.recoveryPhase = OnboardingOtpPhase.deliveryFailed,
  }) : assert(
         recoveryPhase == OnboardingOtpPhase.deliveryFailed ||
             recoveryPhase == OnboardingOtpPhase.locked,
       );

  final SubmissionOutcome<OnboardingOtpChallenge> outcome;
  final DateTime? retryAvailableAt;
  final OnboardingOtpPhase recoveryPhase;
}

typedef OtpResender = Future<OtpResendResult> Function(
  OnboardingOtpChallenge challenge,
);

/// Route-local state. The provider supplies eligibility and all outcomes; no
/// expiry, attempt limit, or session policy is inferred from a countdown.
class OnboardingOtpController extends ChangeNotifier {
  OnboardingOtpController({
    required OnboardingOtpChallenge challenge,
    required this._verify,
    required this._resend,
    DateTime Function()? now,
    this._session,
    this._funnel = const OnboardingFunnel(),
  }) : _challenge = challenge,
       _phase = challenge.initialPhase,
       _resendAvailableAt = challenge.resendAvailableAt,
       _acceptedChallengeIds = {challenge.id},
       _now = now ?? DateTime.now {
    _session?.addListener(_sessionChanged);
    if (_session?.accountId != null) abandon();
    _funnel.record(OnboardingFunnelStep.otp, OnboardingFunnelAction.entry);
  }

  OnboardingOtpChallenge? _challenge;
  final OtpVerifier _verify;
  final OtpResender _resend;
  final DateTime Function() _now;
  final ConfirmedSession? _session;
  final OnboardingFunnel _funnel;
  final Set<String> _acceptedChallengeIds;
  OnboardingOtpPhase _phase;
  DateTime? _resendAvailableAt;
  String _code = '';
  bool _resent = false;
  bool _closed = false;
  OnboardingOtpPhase? _resendOrigin;

  /// Active-route accessor. After cancellation or session replacement the
  /// challenge and recipient are removed, and no action may use them.
  OnboardingOtpChallenge get challenge => _challenge!;
  OnboardingOtpChallenge? get activeChallenge => _challenge;
  bool get isClosed => _closed;
  OnboardingOtpPhase get phase => _phase;
  String get code => _code;
  bool get resent => _resent;
  OnboardingOtpPhase get displayPhase =>
      phase == OnboardingOtpPhase.resending ? _resendOrigin! : phase;
  bool get canEnter =>
      !_closed &&
      (phase == OnboardingOtpPhase.entry ||
          phase == OnboardingOtpPhase.incorrect);
  bool get isBusy =>
      phase == OnboardingOtpPhase.verifying ||
      phase == OnboardingOtpPhase.resending;
  int? get resendSeconds {
    final availableAt = _resendAvailableAt;
    if (availableAt == null) return null;
    final remaining = availableAt.difference(_now()).inMilliseconds;
    return remaining <= 0 ? 0 : (remaining + 999) ~/ 1000;
  }

  bool get canResend =>
      !_closed &&
      !isBusy &&
      phase != OnboardingOtpPhase.verified &&
      phase != OnboardingOtpPhase.unavailable &&
      resendSeconds == 0;

  Future<OtpVerifiedCustomer?> enterCode(String code) async {
    if (!canEnter ||
        code == _code ||
        code.length > challenge.codeLength ||
        !RegExp(r'^\d*$').hasMatch(code)) {
      return null;
    }
    _code = code;
    _resent = false;
    _phase = OnboardingOtpPhase.entry;
    if (code.length != challenge.codeLength) {
      notifyListeners();
      return null;
    }
    final current = challenge;
    _phase = OnboardingOtpPhase.verifying;
    _funnel.record(OnboardingFunnelStep.otp, OnboardingFunnelAction.submit);
    notifyListeners();
    if (_closed) return null;
    final OtpVerificationOutcome result;
    try {
      result = await _verify(current, code);
    } on Object {
      if (!_closed && current == challenge) {
        _phase = OnboardingOtpPhase.unavailable;
        _resendAvailableAt = null;
        _code = '';
        _recordRecovery(OnboardingFunnelStatus.uncertain);
        notifyListeners();
      }
      return null;
    }
    if (_closed || current != challenge) return null;
    switch (result) {
      case OtpVerificationConfirmed(:final customer):
        if (customer is OtpReturningCustomer &&
            customer.accountId.trim().isEmpty) {
          _phase = OnboardingOtpPhase.unavailable;
          _resendAvailableAt = null;
          _code = '';
          _recordRecovery(OnboardingFunnelStatus.unavailable);
          notifyListeners();
          return null;
        }
        _phase = OnboardingOtpPhase.verified;
        _resendAvailableAt = null;
        _code = '';
        _funnel.record(
          OnboardingFunnelStep.otp,
          OnboardingFunnelAction.confirmed,
        );
        notifyListeners();
        return _closed ? null : customer;
      case OtpVerificationRejected(:final phase, :final resendAvailableAt):
        _phase = phase;
        _resendAvailableAt = phase == OnboardingOtpPhase.unavailable
            ? null
            : resendAvailableAt;
        if (phase != OnboardingOtpPhase.incorrect) _code = '';
        _recordRecovery(switch (phase) {
          OnboardingOtpPhase.incorrect => OnboardingFunnelStatus.incorrect,
          OnboardingOtpPhase.expired => OnboardingFunnelStatus.expired,
          OnboardingOtpPhase.locked => OnboardingFunnelStatus.locked,
          _ => OnboardingFunnelStatus.unavailable,
        });
        notifyListeners();
        return null;
    }
  }

  void tryAnotherCode() {
    if (phase != OnboardingOtpPhase.incorrect || _closed) return;
    _code = '';
    _phase = OnboardingOtpPhase.entry;
    _recordRecovery(OnboardingFunnelStatus.retryAllowed);
    notifyListeners();
  }

  Future<void> resend() async {
    if (!canResend) return;
    final previous = challenge;
    _resendOrigin = phase;
    _code = '';
    _resent = false;
    _phase = OnboardingOtpPhase.resending;
    _funnel.record(
      OnboardingFunnelStep.otp,
      OnboardingFunnelAction.submit,
      OnboardingFunnelStatus.resend,
    );
    notifyListeners();
    if (_closed) return;
    OtpResendResult result;
    try {
      result = await _resend(previous);
    } on Object {
      result = const OtpResendResult(SubmissionUncertain());
    }
    if (_closed || previous != challenge) return;
    switch (result.outcome) {
      case SubmissionConfirmed(:final value)
          when value.request == previous.request &&
              value.id.trim().isNotEmpty &&
              !_acceptedChallengeIds.contains(value.id) &&
              value.codeLength == previous.codeLength &&
              value.initialPhase == OnboardingOtpPhase.entry:
        _challenge = value;
        _acceptedChallengeIds.add(value.id);
        _resendAvailableAt = value.resendAvailableAt;
        _phase = OnboardingOtpPhase.entry;
        _resent = true;
        _funnel.record(
          OnboardingFunnelStep.otp,
          OnboardingFunnelAction.confirmed,
          OnboardingFunnelStatus.resend,
        );
      case SubmissionRetryAllowed():
        _phase = result.recoveryPhase;
        _resendAvailableAt = result.retryAvailableAt;
        _recordRecovery(OnboardingFunnelStatus.retryAllowed);
      default:
        _phase = OnboardingOtpPhase.unavailable;
        _resendAvailableAt = null;
        _recordRecovery(OnboardingFunnelStatus.uncertain);
    }
    notifyListeners();
  }

  /// Invalidate this route before leaving, including during the pop animation.
  /// In-flight results from the previous destination cannot route a customer.
  void abandon() {
    _closed = true;
    _code = '';
    _challenge = null;
    _acceptedChallengeIds.clear();
    _phase = OnboardingOtpPhase.unavailable;
    _resendAvailableAt = null;
    _resendOrigin = null;
    _resent = false;
  }

  void _recordRecovery(OnboardingFunnelStatus status) => _funnel.record(
    OnboardingFunnelStep.otp,
    OnboardingFunnelAction.recovery,
    status,
  );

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
