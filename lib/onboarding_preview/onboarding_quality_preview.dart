import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../design_system/tokens/bateriku_tokens.dart';
import '../design_system/widgets/bateriku_button.dart';
import '../design_system/widgets/bateriku_dropdown_field.dart';
import '../design_system/widgets/bateriku_toggle_controls.dart';
import '../features/onboarding/state/onboarding_entry_controller.dart';
import '../features/onboarding/state/onboarding_funnel.dart';
import '../features/onboarding/state/onboarding_otp_controller.dart';
import 'onboarding_otp_preview.dart';
import 'onboarding_phone_preview.dart';
import 'onboarding_profile_fixture.dart';

enum OnboardingQualityScenario {
  timeout('Authentication timeout and retry'),
  events('Sensitive-data event verification'),
  compact('Compact layout'),
  enlarged('Enlarged text'),
  focus('Accessibility and focus recovery');

  const OnboardingQualityScenario(this.label);
  final String label;
}

/// Engineering preview controls only. The actual feature screens keep their
/// accepted layouts and the platform keyboard. The event ledger can hold only
/// the restricted funnel enums emitted by those controllers.
class OnboardingQualityPreview extends StatefulWidget {
  const OnboardingQualityPreview({super.key, required this.scenario});
  final OnboardingQualityScenario scenario;

  @override
  State<OnboardingQualityPreview> createState() =>
      _OnboardingQualityPreviewState();
}

class _OnboardingQualityPreviewState extends State<OnboardingQualityPreview> {
  final _events = <OnboardingFunnelEvent>[];
  late final _funnel = OnboardingFunnel(_events.add);
  late bool _compact = widget.scenario == OnboardingQualityScenario.compact;
  // Zero represents the device's actual text scale in this internal selector.
  late double _scale = widget.scenario == OnboardingQualityScenario.enlarged
      ? 2.0
      : 0;

  static const _scales = [
    BaterikuDropdownOption(value: 0.0, label: 'System'),
    BaterikuDropdownOption(value: 1.0, label: '1.0x'),
    BaterikuDropdownOption(value: 1.25, label: '1.25x'),
    BaterikuDropdownOption(value: 1.5, label: '1.5x'),
    BaterikuDropdownOption(value: 2.0, label: '2.0x'),
  ];

  Future<void> _open(Widget child) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => LayoutBuilder(
          builder: (context, constraints) {
            final size = Size(
              _compact
                  ? math.min(360, constraints.maxWidth)
                  : constraints.maxWidth,
              _compact
                  ? math.min(640, constraints.maxHeight)
                  : constraints.maxHeight,
            );
            final media = MediaQuery.of(context);
            return Align(
              alignment: Alignment.topCenter,
              child: SizedBox.fromSize(
                size: size,
                child: MediaQuery(
                  data: media.copyWith(
                    size: size,
                    textScaler: _scale == 0
                        ? media.textScaler
                        : TextScaler.linear(_scale),
                  ),
                  child: child,
                ),
              ),
            );
          },
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  void _phone(PhonePreviewScenario scenario) => _open(
    OnboardingPhonePreview(
      intent: OnboardingAuthIntent.signIn,
      scenario: scenario,
      funnel: _funnel,
    ),
  );

  void _otp({
    OtpPreviewScenario scenario = OtpPreviewScenario.standard,
    ProfilePreviewScenario profile = ProfilePreviewScenario.standard,
    bool returning = true,
  }) => _open(
    OnboardingOtpPreview(
      fixture: OnboardingOtpFixture(
        request: (
          countryId: OnboardingPhoneFixture.malaysia.id,
          dialCode: OnboardingPhoneFixture.malaysia.dialCode,
          nationalNumber: OnboardingPhoneFixture.sampleNumber,
          intent: returning
              ? OnboardingAuthIntent.signIn
              : OnboardingAuthIntent.createAccount,
        ),
        customer: returning
            ? const OtpReturningCustomer(OnboardingOtpFixture.accountId)
            : const OtpNewCustomer(),
        scenario: scenario,
      ),
      profileScenario: profile,
      funnel: _funnel,
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Accessibility QA'),
      backgroundColor: BaterikuLightColors.surfaceBase,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(BaterikuSpace.space16),
        children: [
          Semantics(
            header: true,
            child: Text(
              widget.scenario.label,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: BaterikuSpace.space12),
          const Text(
            'Internal fixture · Use the real form controls, system keyboard and screen reader.',
          ),
          const SizedBox(height: BaterikuSpace.space12),
          BaterikuSwitch(
            label: 'Compact layout',
            value: _compact,
            onChanged: (value) => setState(() => _compact = value),
          ),
          BaterikuDropdownField<double>(
            label: 'Text scaling',
            options: _scales,
            value: _scale,
            onChanged: (value) => setState(() => _scale = value),
          ),
          BaterikuButton(
            label: 'Reset preview settings',
            variant: ButtonVariant.secondary,
            onPressed: () => setState(() {
              _compact = false;
              _scale = 0;
            }),
          ),
          const SizedBox(height: BaterikuSpace.space16),
          for (final (label, action) in <(String, VoidCallback)>[
            (
              'Invalid phone and correction',
              () => _phone(PhonePreviewScenario.invalid),
            ),
            (
              'Phone request · Simulated timeout',
              () => _phone(PhonePreviewScenario.timeout),
            ),
            (
              'Phone request · Retry allowed',
              () => _phone(PhonePreviewScenario.retry),
            ),
            (
              'Phone request · Pending',
              () => _phone(PhonePreviewScenario.loading),
            ),
            ('OTP entry and focus recovery', () => _otp()),
            (
              'OTP verification · Simulated timeout',
              () => _otp(scenario: OtpPreviewScenario.verifyTimeout),
            ),
            (
              'OTP expired · Resend',
              () => _otp(scenario: OtpPreviewScenario.expired),
            ),
            (
              'OTP verification · Pending',
              () => _otp(scenario: OtpPreviewScenario.verifyLoading),
            ),
            (
              'Invalid email and correction',
              () => _otp(
                returning: false,
                profile: ProfilePreviewScenario.invalidEmail,
              ),
            ),
            (
              'Profile save · Retry allowed',
              () => _otp(
                returning: false,
                profile: ProfilePreviewScenario.saveRetry,
              ),
            ),
            (
              'Profile save · Timeout and check status',
              () => _otp(
                returning: false,
                profile: ProfilePreviewScenario.timeout,
              ),
            ),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: BaterikuSpace.space12),
              child: BaterikuButton(
                label: label,
                onPressed: action,
                variant: ButtonVariant.secondary,
              ),
            ),
          const SizedBox(height: BaterikuSpace.space16),
          Semantics(
            header: true,
            child: const Text('Restricted fixture funnel events'),
          ),
          Text('Events recorded: ${_events.length}'),
          BaterikuButton(
            label: 'Clear event ledger',
            variant: ButtonVariant.secondary,
            onPressed: _events.isEmpty ? null : () => setState(_events.clear),
          ),
          for (final event in _events)
            Text(
              '${event.step.name} · ${event.action.name}${event.status == null ? '' : ' · ${event.status!.name}'}',
            ),
        ],
      ),
    ),
  );
}
