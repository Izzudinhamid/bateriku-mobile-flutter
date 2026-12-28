import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app/state/submission_state.dart';
import '../app/state/confirmed_session.dart';
import '../design_system/assets/bateriku_assets.dart';
import '../features/onboarding/onboarding_policy_navigation.dart';
import '../features/onboarding/screens/onboarding_phone_screen.dart';
import '../features/onboarding/state/onboarding_entry_controller.dart';
import '../features/onboarding/state/onboarding_phone_controller.dart';
import '../features/onboarding/state/onboarding_otp_controller.dart';
import '../features/onboarding/state/onboarding_funnel.dart';
import 'onboarding_otp_preview.dart';
import 'onboarding_policy_fixture.dart';

enum PhonePreviewScenario {
  standard('Phone entry'),
  invalid('Invalid phone specimen'),
  retry('Phone request fails, then retry'),
  loading('Phone request loading'),
  timeout('Phone request · Simulated timeout'),
  correctedNumber('Change phone number');

  const PhonePreviewScenario(this.label);
  final String label;
}

/// Only the explicit synthetic sample and correction are accepted here.
/// Neither establishes production number validation or normalization rules.
class OnboardingPhoneFixture {
  OnboardingPhoneFixture({
    required OnboardingAuthIntent intent,
    this.scenario = PhonePreviewScenario.standard,
    String? initialInput,
    ConfirmedSession? session,
    OnboardingFunnel funnel = const OnboardingFunnel(),
  }) {
    controller = OnboardingPhoneController(
      countries: const [malaysia],
      initialCountry: malaysia,
      intent: intent,
      validate: validate,
      send: _send,
      session: session,
      funnel: funnel,
      initialInput:
          initialInput ??
          switch (scenario) {
            PhonePreviewScenario.standard => '',
            PhonePreviewScenario.invalid => '11 123',
            _ => sampleNumber,
          },
    );
  }

  static const malaysia = OnboardingCountry(
    id: 'MY',
    name: 'Malaysia',
    dialCode: '+60',
    flagAsset: BaterikuAssets.malaysiaFlag,
  );
  static const sampleNumber = '1112345678';
  static const correctedNumber = '1112345679';
  final PhonePreviewScenario scenario;
  late final OnboardingPhoneController controller;
  final _pending = Completer<SubmissionOutcome<PhoneVerificationRequest>>();
  int sendCalls = 0;

  static PhoneValidation validate(OnboardingCountry country, String input) {
    if (input.trim().isEmpty) return const PhoneValidation.empty();
    // Explicit fixture spellings from the Figma specimens, not number rules.
    if (country.id == malaysia.id &&
        (input == sampleNumber || input == '11 12345678')) {
      return const PhoneValidation.valid(sampleNumber);
    }
    if (country.id == malaysia.id && input == correctedNumber) {
      return const PhoneValidation.valid(correctedNumber);
    }
    return const PhoneValidation.invalid('Invalid phone number');
  }

  Future<SubmissionOutcome<PhoneVerificationRequest>> _send(
    PhoneVerificationRequest request,
  ) async {
    sendCalls++;
    if (scenario == PhonePreviewScenario.loading) return _pending.future;
    if (scenario == PhonePreviewScenario.timeout) {
      throw TimeoutException('Fixture timeout');
    }
    if (scenario == PhonePreviewScenario.retry && sendCalls == 1) {
      return const SubmissionRetryAllowed();
    }
    return SubmissionConfirmed(request);
  }

  void dispose() {
    controller.dispose();
    if (!_pending.isCompleted) _pending.complete(const SubmissionUncertain());
  }
}

class OnboardingPhonePreview extends StatefulWidget {
  const OnboardingPhonePreview({
    super.key,
    required this.intent,
    this.scenario = PhonePreviewScenario.standard,
    this.returnToEntryHost = false,
    this.protectedSession,
    this.verifiedCustomer,
    this.initialInput,
    this.policyNavigation,
    this.funnel = const OnboardingFunnel(),
    this.showSignedInConfirmation = false,
  });
  final OnboardingAuthIntent intent;
  final PhonePreviewScenario scenario;
  final bool returnToEntryHost;
  final ConfirmedSession? protectedSession;
  final OtpVerifiedCustomer? verifiedCustomer;
  final String? initialInput;
  final OnboardingPolicyNavigation? policyNavigation;
  final OnboardingFunnel funnel;
  final bool showSignedInConfirmation;

  @override
  State<OnboardingPhonePreview> createState() => _OnboardingPhonePreviewState();
}

class _OnboardingPhonePreviewState extends State<OnboardingPhonePreview> {
  late final fixture = OnboardingPhoneFixture(
    intent: widget.intent,
    scenario: widget.scenario,
    initialInput: widget.initialInput,
    session: widget.protectedSession,
    funnel: widget.funnel,
  );
  late final _policyNavigation =
      widget.policyNavigation ?? onboardingPolicyFixture();

  OnboardingOtpFixture? _otpFixture;
  int? _otpSendCount;
  PhoneVerificationRequest? _otpRequest;

  @override
  void initState() {
    super.initState();
    widget.protectedSession?.addListener(_clearPreviousSession);
  }

  void _clearPreviousSession() {
    _otpFixture?.cancelPending();
    _otpFixture = null;
    _otpRequest = null;
    _otpSendCount = null;
  }

  Future<void> _openVerification(
    BuildContext context,
    PhoneVerificationRequest request,
  ) async {
    if (fixture.controller.isClosed) return;
    if (_otpSendCount != fixture.sendCalls || _otpRequest != request) {
      _otpFixture = OnboardingOtpFixture(
        request: request,
        customer:
            widget.verifiedCustomer ??
            (widget.intent == OnboardingAuthIntent.createAccount
                ? const OtpNewCustomer()
                : const OtpReturningCustomer(OnboardingOtpFixture.accountId)),
        challengeReference: 'fixture-phone-${fixture.sendCalls}',
        scenario:
            widget.scenario == PhonePreviewScenario.correctedNumber &&
                request.nationalNumber == OnboardingPhoneFixture.sampleNumber
            ? OtpPreviewScenario.expired
            : OtpPreviewScenario.standard,
      );
      _otpSendCount = fixture.sendCalls;
      _otpRequest = request;
    }
    final otpFixture = _otpFixture!;
    final route = MaterialPageRoute<String>(
      builder: (_) => OnboardingOtpPreview(
        fixture: otpFixture,
        returnToEntryHost: widget.returnToEntryHost,
        protectedSession: widget.protectedSession,
        funnel: widget.funnel,
        showSignedInConfirmation: widget.showSignedInConfirmation,
      ),
    );
    final result = await Navigator.of(context).push(route);
    // Restore the retained phone field only after the old OTP overlay and
    // its native editor are gone, including during an iOS reverse animation.
    await route.completed;
    if (mounted &&
        result != null &&
        !fixture.controller.isClosed &&
        widget.returnToEntryHost &&
        ModalRoute.of(this.context)?.isCurrent == true) {
      Navigator.of(this.context).pop(result);
    }
  }

  @override
  void dispose() {
    widget.protectedSession?.removeListener(_clearPreviousSession);
    _clearPreviousSession();
    fixture.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => OnboardingPhoneScreen(
    controller: fixture.controller,
    onClose: () => Navigator.of(context).pop(),
    openPolicy: _policyNavigation.open,
    openVerification: _openVerification,
  );
}
