import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app/navigation/app_navigation_controller.dart';
import '../app/navigation/app_route.dart';
import '../app/state/confirmed_session.dart';
import '../app/state/submission_state.dart';
import '../design_system/theme/bateriku_theme.dart';
import '../design_system/tokens/bateriku_tokens.dart';
import '../design_system/widgets/bateriku_app_header.dart';
import '../design_system/widgets/bateriku_stacked_footer.dart';
import '../features/onboarding/screens/onboarding_otp_screen.dart';
import '../features/onboarding/screens/onboarding_profile_screen.dart';
import '../features/onboarding/screens/onboarding_signed_in_screen.dart';
import '../features/onboarding/state/onboarding_otp_controller.dart';
import '../features/onboarding/state/onboarding_funnel.dart';
import '../features/onboarding/state/onboarding_phone_controller.dart';
import '../features/onboarding/state/onboarding_profile_controller.dart';
import 'onboarding_profile_fixture.dart';

enum OtpPreviewScenario {
  standard('OTP entry'),
  expired('OTP · Code expired'),
  deliveryFailed('OTP · Delivery failed'),
  verifyLoading('OTP · Verification loading'),
  verifyTimeout('OTP · Simulated timeout'),
  resendLoading('OTP · Resend loading'),
  locked('OTP · Resend unavailable'),
  resendAvailable('OTP · Resend available'),
  resendConfirmed('OTP · Resend confirmed'),
  resendRetry('OTP · Resend fails, then retry'),
  lockedUnavailable('OTP · Lockout without retry time');

  const OtpPreviewScenario(this.label);
  final String label;
}

/// Development-only provider. The six-digit sample and five-second visible
/// countdown come from the Figma walkthrough. No production policy is implied.
class OnboardingOtpFixture {
  OnboardingOtpFixture({
    required PhoneVerificationRequest request,
    required this.customer,
    this.scenario = OtpPreviewScenario.standard,
    this.challengeReference = 'fixture-challenge',
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now {
    final phase = switch (scenario) {
      OtpPreviewScenario.expired => OnboardingOtpPhase.expired,
      OtpPreviewScenario.deliveryFailed => OnboardingOtpPhase.deliveryFailed,
      OtpPreviewScenario.locked ||
      OtpPreviewScenario.lockedUnavailable => OnboardingOtpPhase.locked,
      _ => OnboardingOtpPhase.entry,
    };
    _challenge = OnboardingOtpChallenge(
      id: '$challengeReference-1',
      request: request,
      codeLength: 6,
      resendAvailableAt: switch (scenario) {
        OtpPreviewScenario.lockedUnavailable => null,
        OtpPreviewScenario.expired ||
        OtpPreviewScenario.deliveryFailed ||
        OtpPreviewScenario.resendAvailable ||
        OtpPreviewScenario.resendConfirmed ||
        OtpPreviewScenario.resendRetry => _now(),
        _ => _now().add(countdown),
      },
      initialPhase: phase,
    );
  }

  static const sampleCode = '967708';
  static const incorrectCode = '000000';
  static const expiredCode = '999999';
  static const lockedCode = '000001';
  static const countdown = Duration(seconds: 5);
  static const accountId = 'fixture-account-01';
  final DateTime Function() _now;
  final OtpVerifiedCustomer customer;
  final OtpPreviewScenario scenario;
  final String challengeReference;
  late OnboardingOtpChallenge _challenge;
  int verifyCalls = 0;
  int resendCalls = 0;
  Completer<OtpVerificationOutcome>? _pendingVerify;
  int _challengeSequence = 1;
  Completer<OtpResendResult>? _pendingResend;

  OnboardingOtpController createController({
    ConfirmedSession? session,
    OnboardingFunnel funnel = const OnboardingFunnel(),
  }) => OnboardingOtpController(
    challenge: _challenge,
    verify: _verify,
    resend: _resend,
    now: _now,
    session: session,
    funnel: funnel,
  );

  Future<OtpVerificationOutcome> _verify(
    OnboardingOtpChallenge challenge,
    String code,
  ) async {
    if (!_isCurrent(challenge)) {
      return const OtpVerificationRejected(
        OnboardingOtpPhase.unavailable,
        resendAvailableAt: null,
      );
    }
    verifyCalls++;
    if (scenario == OtpPreviewScenario.verifyLoading) {
      _pendingVerify = Completer();
      return _pendingVerify!.future;
    }
    if (scenario == OtpPreviewScenario.verifyTimeout) {
      throw TimeoutException('Fixture timeout');
    }
    if (code == sampleCode) return OtpVerificationConfirmed(customer);
    if (code == expiredCode || code == lockedCode) {
      final phase = code == expiredCode
          ? OnboardingOtpPhase.expired
          : OnboardingOtpPhase.locked;
      _setRecovery(
        challenge,
        phase,
        phase == OnboardingOtpPhase.expired ? _now() : _now().add(countdown),
      );
      return OtpVerificationRejected(
        phase,
        resendAvailableAt: _challenge.resendAvailableAt,
      );
    }
    return OtpVerificationRejected(
      OnboardingOtpPhase.incorrect,
      resendAvailableAt: challenge.resendAvailableAt,
    );
  }

  bool _isCurrent(OnboardingOtpChallenge challenge) =>
      challenge.id == _challenge.id && challenge.request == _challenge.request;

  void _setRecovery(
    OnboardingOtpChallenge challenge,
    OnboardingOtpPhase phase,
    DateTime? availableAt,
  ) {
    _challenge = OnboardingOtpChallenge(
      id: challenge.id,
      request: challenge.request,
      codeLength: challenge.codeLength,
      resendAvailableAt: availableAt,
      initialPhase: phase,
    );
  }

  Future<OtpResendResult> _resend(OnboardingOtpChallenge challenge) async {
    final availableAt = _challenge.resendAvailableAt;
    if (!_isCurrent(challenge) ||
        availableAt == null ||
        _now().isBefore(availableAt)) {
      return const OtpResendResult(SubmissionUncertain());
    }
    resendCalls++;
    if (scenario == OtpPreviewScenario.resendLoading) {
      _pendingResend = Completer();
      return _pendingResend!.future;
    }
    if (scenario == OtpPreviewScenario.resendRetry && resendCalls == 1) {
      final retryAt = _now().add(countdown);
      _setRecovery(challenge, OnboardingOtpPhase.deliveryFailed, retryAt);
      return OtpResendResult(
        const SubmissionRetryAllowed(),
        retryAvailableAt: retryAt,
      );
    }
    _challenge = OnboardingOtpChallenge(
      id: '$challengeReference-${++_challengeSequence}',
      request: challenge.request,
      codeLength: challenge.codeLength,
      resendAvailableAt: _now().add(countdown),
    );
    return OtpResendResult(SubmissionConfirmed(_challenge));
  }

  void cancelPending() {
    final verify = _pendingVerify;
    if (verify != null && !verify.isCompleted) {
      _setRecovery(_challenge, OnboardingOtpPhase.unavailable, null);
      verify.complete(
        const OtpVerificationRejected(
          OnboardingOtpPhase.unavailable,
          resendAvailableAt: null,
        ),
      );
    }
    final resend = _pendingResend;
    if (resend != null && !resend.isCompleted) {
      _setRecovery(_challenge, OnboardingOtpPhase.unavailable, null);
      resend.complete(const OtpResendResult(SubmissionUncertain()));
    }
  }

  void invalidateUncertainProfile() {
    _setRecovery(_challenge, OnboardingOtpPhase.unavailable, null);
  }
}

/// Internal host for the real OTP screen. A returning result may be transferred
/// to the existing Welcome host; standalone specimens use the same UI-10/11
/// contracts to display the exact fixture outcome.
class OnboardingOtpPreview extends StatefulWidget {
  const OnboardingOtpPreview({
    super.key,
    required this.fixture,
    this.returnToEntryHost = false,
    this.protectedDestination,
    this.onChangeNumber,
    this.profileScenario = ProfilePreviewScenario.standard,
    this.protectedSession,
    this.funnel = const OnboardingFunnel(),
    this.showSignedInConfirmation = false,
  });

  final OnboardingOtpFixture fixture;
  final bool returnToEntryHost;
  final AppRoute? protectedDestination;
  final void Function(BuildContext context)? onChangeNumber;
  final ProfilePreviewScenario profileScenario;

  /// When supplied, the host owns the confirmed session and pending route.
  /// A confirmed result returns directly to that host.
  final ConfirmedSession? protectedSession;
  final OnboardingFunnel funnel;
  final bool showSignedInConfirmation;

  @override
  State<OnboardingOtpPreview> createState() => _OnboardingOtpPreviewState();
}

class _OnboardingOtpPreviewState extends State<OnboardingOtpPreview> {
  late final _session = widget.protectedSession ?? ConfirmedSession();
  late final _controller = widget.fixture.createController(
    session: _session,
    funnel: widget.funnel,
  );
  late final _navigation = AppNavigationController(
    accessPolicy: (route) => route.destination == AppDestination.home
        ? RouteAccess.public
        : RouteAccess.signInRequired,
    resolveRecord: (_, _) async => RecordAccess.unavailable,
  );
  OtpReturningCustomer? _confirmedReturning;
  OnboardingProfileFixture? _profileFixture;
  OnboardingProfileController? _profileController;
  bool _completing = false;
  ({String title, String message})? _handoff;

  @override
  void initState() {
    super.initState();
    // Register before building any authentication child. The host clears its
    // acknowledged result as well as the child controller's draft on change.
    widget.protectedSession?.addListener(_sessionChanged);
    if (!widget.returnToEntryHost) {
      unawaited(
        _navigation.open(
          widget.protectedDestination ?? const AppRoute.signIn(),
        ),
      );
    }
    if (widget.fixture.scenario == OtpPreviewScenario.resendConfirmed) {
      unawaited(_controller.resend());
    }
  }

  void _sessionChanged() {
    if (!mounted) return;
    setState(() {
      _confirmedReturning = null;
      _handoff = null;
      _completing = false;
    });
  }

  Future<void> _verified(OtpVerifiedCustomer customer) async {
    if (!mounted ||
        _controller.isClosed ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    if (customer is OtpReturningCustomer) {
      if (!widget.showSignedInConfirmation &&
          (widget.protectedDestination != null ||
              widget.protectedSession != null)) {
        await _finishConfirmed(customer.accountId);
      } else {
        setState(() => _confirmedReturning = customer);
      }
    } else if (customer is OtpNewCustomer) {
      final fixture = OnboardingProfileFixture(
        scenario: widget.profileScenario,
      );
      setState(() {
        _profileFixture = fixture;
        _profileController = fixture.createController(
          verifiedChallengeId: _controller.challenge.id,
          session: _session,
          funnel: widget.funnel,
        );
      });
    }
  }

  Future<void> _finishConfirmed(String accountId) async {
    if (_completing ||
        !mounted ||
        _controller.isClosed ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    setState(() => _completing = true);
    if (widget.returnToEntryHost) {
      Navigator.of(context).pop(accountId);
      return;
    }
    final outcome = await _navigation.completeSignIn(accountId);
    if (!mounted || _controller.isClosed) return;
    if (outcome == NavigationOutcome.ignored ||
        _navigation.accountId != accountId) {
      _showHandoff(
        title: 'Navigation recovery handoff',
        message: 'Unable to continue to the requested destination.',
      );
      return;
    }
    _session.replace(accountId);
    final route = _navigation.current.route;
    final draft = route.draft;
    if (route.destination == AppDestination.recovery) {
      _showHandoff(
        title: 'Navigation recovery handoff',
        message: 'The requested destination is unavailable.',
      );
      return;
    }
    _showHandoff(
      title: route.destination == AppDestination.home
          ? 'Signed-in Home handoff'
          : 'Protected destination handoff',
      message: draft == null
          ? 'The fixture session is confirmed. Homepage is a later milestone.'
          : 'Original booking draft ${draft.draftId} and vehicle ${draft.vehicleId} resumed.',
    );
  }

  void _showHandoff({required String title, required String message}) {
    // Retain the OTP route until the user leaves the handoff. Replacing it
    // would complete the phone route's await and restore its keyboard early.
    setState(() => _handoff = (title: title, message: message));
  }

  @override
  void dispose() {
    widget.protectedSession?.removeListener(_sessionChanged);
    _profileController?.dispose();
    if (_profileFixture?.cancelPending() ?? false) {
      widget.fixture.invalidateUncertainProfile();
    }
    _controller.dispose();
    widget.fixture.cancelPending();
    if (!widget.returnToEntryHost) _navigation.dispose();
    if (widget.protectedSession == null) _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_handoff case final handoff?) {
      return _OtpHandoff(title: handoff.title, message: handoff.message);
    }
    if (_confirmedReturning case final customer?) {
      return OnboardingSignedInScreen(
        onContinue: _completing
            ? null
            : () => _finishConfirmed(customer.accountId),
      );
    }
    if (_profileController case final profile?) {
      return OnboardingProfileScreen(
        controller: profile,
        onBack: () => Navigator.of(context).pop(),
        onCreated: (created) => _finishConfirmed(created.accountId),
      );
    }
    return OnboardingOtpScreen(
      controller: _controller,
      onBack: () => Navigator.of(context).pop(),
      onChangeNumber: widget.onChangeNumber == null
          ? null
          : () => widget.onChangeNumber!(context),
      onVerified: _verified,
    );
  }
}

class _OtpHandoff extends StatelessWidget {
  const _OtpHandoff({required this.title, required this.message});
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: BaterikuOnboardingColors.phoneSurface,
    body: SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: BaterikuComponentSizes.onboardingWelcomeHeaderHeight,
            child: Align(
              alignment: Alignment.centerLeft,
              child: BaterikuHeaderAction(
                kind: BaterikuHeaderActionKind.back,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(BaterikuSpace.space16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: BaterikuSpace.space8,
                children: [
                  Text(
                    title,
                    style: BaterikuTypography.headingScreen.toTextStyle(
                      color: BaterikuSemanticColors.textPrimary,
                    ),
                  ),
                  Text(
                    message,
                    style: BaterikuTypography.bodyInput.toTextStyle(
                      color: BaterikuSemanticColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          BaterikuStackedFooter(
            primary: BaterikuFooterAction(
              label: 'Back to preview',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      ),
    ),
  );
}
