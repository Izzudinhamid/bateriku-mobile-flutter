import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/theme/bateriku_theme.dart';
import '../../../design_system/tokens/bateriku_tokens.dart';
import '../../../design_system/widgets/bateriku_app_header.dart';
import '../../../design_system/widgets/bateriku_button.dart';
import '../../../design_system/widgets/bateriku_feedback.dart';
import '../../../design_system/widgets/bateriku_stacked_footer.dart';
import '../../../design_system/widgets/bateriku_text_link.dart';
import '../state/onboarding_otp_controller.dart';
import '../state/onboarding_phone_controller.dart';
import '../widgets/onboarding_otp_input.dart';

/// ONB-03 common sign-up and sign-in OTP screens. Figma 514:23963,
/// 514:23978, 514:23997, 514:24029, 514:24044, 514:25465 and 674:2319.
class OnboardingOtpScreen extends StatefulWidget {
  const OnboardingOtpScreen({
    super.key,
    required this.controller,
    required this.onBack,
    required this.onVerified,
    this.onChangeNumber,
  });

  final OnboardingOtpController controller;
  final VoidCallback onBack;
  final Future<void> Function(OtpVerifiedCustomer customer) onVerified;
  final VoidCallback? onChangeNumber;

  @override
  State<OnboardingOtpScreen> createState() => _OnboardingOtpScreenState();
}

class _OnboardingOtpScreenState extends State<OnboardingOtpScreen> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  Timer? _ticker;

  OnboardingOtpController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onStateChanged);
    _startCountdown();
    _restoreFocus();
  }

  void _startCountdown() {
    _ticker?.cancel();
    if ((_controller.resendSeconds ?? 0) == 0) return;
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {});
      if ((_controller.resendSeconds ?? 0) == 0) timer.cancel();
    });
  }

  void _onStateChanged() {
    if (!mounted) return;
    if (_controller.isClosed) {
      _syncEditor();
      _focus.unfocus();
    }
    _startCountdown();
    setState(() {});
  }

  void _restoreFocus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _controller.canEnter) _focus.requestFocus();
    });
  }

  void _syncEditor() {
    if (_text.text == _controller.code) return;
    _text.value = TextEditingValue(
      text: _controller.code,
      selection: TextSelection.collapsed(offset: _controller.code.length),
    );
  }

  Future<void> _enterCode(String value) async {
    final customer = await _controller.enterCode(value);
    if (!mounted) return;
    _syncEditor();
    if (customer != null &&
        !_controller.isClosed &&
        ModalRoute.of(context)?.isCurrent != false) {
      _focus.unfocus();
      await widget.onVerified(customer);
    } else if (_controller.canEnter) {
      _restoreFocus();
    } else {
      _focus.unfocus();
    }
  }

  Future<void> _resend() async {
    if (!_controller.canResend) return;
    final pending = _controller.resend();
    _syncEditor();
    await pending;
    if (!mounted) return;
    _syncEditor();
    if (_controller.canEnter) {
      _restoreFocus();
    } else {
      _focus.unfocus();
    }
  }

  void _leave(VoidCallback action) {
    _controller.abandon();
    _focus.unfocus();
    action();
  }

  void _retryCode() {
    _controller.tryAnotherCode();
    _syncEditor();
    _restoreFocus();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _controller.removeListener(_onStateChanged);
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final displayPhase = _controller.displayPhase;
    final availableHeight =
        MediaQuery.sizeOf(context).height -
        MediaQuery.viewInsetsOf(context).bottom -
        MediaQuery.paddingOf(context).top;
    final compact =
        displayPhase == OnboardingOtpPhase.incorrect &&
        availableHeight <
            BaterikuComponentSizes.onboardingPhoneReferenceAvailableHeight;
    final locked = displayPhase == OnboardingOtpPhase.locked;
    final recovery =
        locked ||
        displayPhase == OnboardingOtpPhase.expired ||
        displayPhase == OnboardingOtpPhase.deliveryFailed ||
        displayPhase == OnboardingOtpPhase.unavailable;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: PopScope(
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) _controller.abandon();
        },
        child: Scaffold(
          backgroundColor: recovery && !locked
              ? BaterikuLightColors.surfaceBase
              : BaterikuOnboardingColors.phoneSurface,
          body: SafeArea(
            bottom: false,
            child: AutofillGroup(
              onDisposeAction: AutofillContextAction.cancel,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height:
                        BaterikuComponentSizes.onboardingWelcomeHeaderHeight,
                    child: Padding(
                      padding: const EdgeInsets.only(
                        left: BaterikuSpace.space4,
                      ),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: BaterikuHeaderAction(
                          kind: BaterikuHeaderActionKind.back,
                          onPressed: () => _leave(widget.onBack),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: CustomScrollView(
                      slivers: [
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(
                            BaterikuSpace.space16,
                            recovery && !locked ? BaterikuSpace.space4 : 0,
                            BaterikuSpace.space16,
                            0,
                          ),
                          sliver: SliverToBoxAdapter(
                            child: recovery
                                ? _recoveryContent(displayPhase)
                                : _entryContent(compact),
                          ),
                        ),
                        if (!recovery &&
                            (displayPhase == OnboardingOtpPhase.incorrect ||
                                _controller.resent))
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  BaterikuSpace.space16,
                                  BaterikuSpace.space16,
                                  BaterikuSpace.space16,
                                  BaterikuSpace.space32,
                                ),
                                child:
                                    displayPhase == OnboardingOtpPhase.incorrect
                                    ? Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        spacing: BaterikuSpace.space16,
                                        children: [
                                          const BaterikuFeedbackBanner(
                                            tone: BaterikuBannerTone.negative,
                                            title:
                                                'Oops! That OTP is incorrect.',
                                            message: 'Please check the code and try again.',
                                            liveRegion: true,
                                          ),
                                          BaterikuButton(
                                            label: 'Try another code',
                                            variant: ButtonVariant.secondary,
                                            onPressed: _controller.canEnter
                                                ? _retryCode
                                                : null,
                                          ),
                                        ],
                                      )
                                    : const BaterikuFeedbackBanner(
                                        tone: BaterikuBannerTone.positive,
                                        title: 'OTP resent successfully',
                                        message: '',
                                        liveRegion: true,
                                      ),
                              ),
                            ),
                          ),
                        if (recovery)
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: _recoveryFooter(displayPhase),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _heading() => Semantics(
    header: true,
    child: Text(
      'Verify OTP',
      style: BaterikuTypography.headingScreen.toTextStyle(
        color: BaterikuSemanticColors.textPrimary,
      ),
    ),
  );

  Widget _entryContent(bool compact) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _heading(),
      const SizedBox(height: BaterikuSpace.space8),
      if (compact)
        Text(
          'Enter the code sent to ${_controller.challenge.request.displayNumber}.',
          style: BaterikuTypography.bodyInput.toTextStyle(
            color: BaterikuSemanticColors.textSecondary,
          ),
        )
      else
        Text.rich(
          TextSpan(
            style: BaterikuTypography.bodyInput.toTextStyle(
              color: BaterikuSemanticColors.textSecondary,
            ),
            children: [
              const TextSpan(
                text: 'Verification code that was sent to your phone number ',
              ),
              TextSpan(
                text: _controller.challenge.request.displayNumber,
                style: const TextStyle(
                  color: BaterikuOnboardingColors.policyLink,
                ),
              ),
            ],
          ),
        ),
      SizedBox(
        height: compact
            ? BaterikuComponentSizes.onboardingOtpCompactGap
            : BaterikuSpace.space32,
      ),
      OnboardingOtpInput(
        controller: _text,
        focusNode: _focus,
        length: _controller.challenge.codeLength,
        enabled: _controller.canEnter,
        compact: compact,
        onChanged: _enterCode,
      ),
      SizedBox(
        height: compact
            ? BaterikuComponentSizes.onboardingOtpCompactGap
            : BaterikuSpace.space16,
      ),
      Center(child: _resendStatus()),
    ],
  );

  Widget _resendStatus() {
    if (_controller.canResend) {
      return BaterikuTextLink(
        label: 'Resend code now',
        onPressed: _resend,
        otpResend: true,
      );
    }
    final seconds = _controller.resendSeconds;
    final label = switch (_controller.phase) {
      OnboardingOtpPhase.verifying => 'Verifying code…',
      OnboardingOtpPhase.verified => 'Code verified',
      OnboardingOtpPhase.resending => 'Requesting verification code…',
      OnboardingOtpPhase.locked => 'Resend unavailable',
      _ when seconds == null || seconds == 0 => 'Resend unavailable',
      _ => 'Resend code in ${_countdown(seconds)}',
    };
    return Semantics(
      liveRegion:
          _controller.isBusy ||
          _controller.phase == OnboardingOtpPhase.verified,
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: BaterikuTypography.bodyComfortable.toTextStyle(
          color: BaterikuSemanticColors.textSecondary,
        ),
      ),
    );
  }

  String _countdown(int seconds) =>
      '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';

  String _lockoutMessage() => switch (_controller.resendSeconds) {
    null => 'Resend unavailable. Return to your phone number.',
    0 => 'Request a new code to verify your phone number.',
    final seconds => 'Please try again in ${_countdown(seconds)}.',
  };

  Widget _recoveryBanner(OnboardingOtpPhase phase) {
    final (title, message) = switch (phase) {
      OnboardingOtpPhase.expired => (
        'Code expired',
        'Request a new code to verify your phone number.',
      ),
      OnboardingOtpPhase.deliveryFailed => (
        'Couldn’t send the code',
        'Check your connection and try again. We’ll send a code to the same number.',
      ),
      OnboardingOtpPhase.locked => (
        'You’ve reached the maximum OTP attempts.',
        _lockoutMessage(),
      ),
      _ => (
        'Unable to verify the code',
        'Return to your phone number and try again when verification is available.',
      ),
    };
    return BaterikuFeedbackBanner(
      tone: BaterikuBannerTone.negative,
      title: title,
      message: message,
      liveRegion:
          phase != OnboardingOtpPhase.locked ||
          (_controller.resendSeconds ?? 0) == 0,
    );
  }

  Widget _recoveryFooter(OnboardingOtpPhase phase) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(
          BaterikuComponentSizes.footerHorizontalInset,
          BaterikuSpace.space16,
          BaterikuComponentSizes.footerHorizontalInset,
          0,
        ),
        child: _recoveryBanner(phase),
      ),
      BaterikuStackedFooter(
        topPadding: BaterikuSpace.space16,
        primary: BaterikuFooterAction(
          label: switch (phase) {
            OnboardingOtpPhase.expired => 'Send a new code',
            OnboardingOtpPhase.locked => 'Resend code now',
            _ => 'Try again',
          },
          onPressed: _controller.canResend ? _resend : null,
          isLoading: _controller.phase == OnboardingOtpPhase.resending,
          loadingAnnouncement: 'Requesting verification code',
        ),
        secondary: BaterikuFooterAction(
          label: 'Change phone number',
          onPressed: _controller.isBusy
              ? null
              : () => _leave(widget.onChangeNumber ?? widget.onBack),
        ),
      ),
    ],
  );

  Widget _recoveryContent(OnboardingOtpPhase phase) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: BaterikuComponentSizes.onboardingTermsGap,
    children: [
      _heading(),
      if (_controller.activeChallenge != null)
        DecoratedBox(
          decoration: const BoxDecoration(
            color: BaterikuSemanticColors.surfaceSoft,
            borderRadius: BorderRadius.all(
              Radius.circular(BaterikuRadius.radius12),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: BaterikuComponentSizes.onboardingOtpRecipientInset,
              vertical: BaterikuSpace.space12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: BaterikuSpace.space4,
              children: [
                Text(
                  'Phone number',
                  style: BaterikuTypography.captionEmphasis.toTextStyle(
                    color: BaterikuSemanticColors.textSecondary,
                  ),
                ),
                Text(
                  _controller.challenge.request.displayNumber,
                  style: BaterikuTypography.labelField.toTextStyle(
                    color: BaterikuSemanticColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      if (phase == OnboardingOtpPhase.locked)
        OnboardingOtpInput(
          controller: _text,
          focusNode: _focus,
          length: _controller.challenge.codeLength,
          enabled: false,
          compact: false,
          onChanged: _enterCode,
        ),
      if (!_controller.canResend &&
          !_controller.isBusy &&
          phase != OnboardingOtpPhase.unavailable)
        Center(child: _resendStatus()),
    ],
  );
}
