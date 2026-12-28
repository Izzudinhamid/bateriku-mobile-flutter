import 'package:material_ui/material_ui.dart';

import '../app/navigation/app_route.dart';
import '../design_system/theme/bateriku_theme.dart';
import '../design_system/tokens/bateriku_tokens.dart';
import '../design_system/widgets/bateriku_button.dart';
import '../features/onboarding/onboarding_entry.dart';
import '../features/onboarding/screens/onboarding_welcome_screen.dart';
import '../features/onboarding/state/onboarding_entry_controller.dart';
import '../features/onboarding/state/onboarding_otp_controller.dart';
import 'onboarding_preview_fixtures.dart';
import 'onboarding_phone_preview.dart';
import 'onboarding_otp_preview.dart';
import 'onboarding_profile_fixture.dart';
import 'onboarding_protected_preview.dart';
import 'onboarding_policy_fixture.dart';
import 'onboarding_permission_fixture.dart';
import 'onboarding_permission_preview.dart';
import 'onboarding_session_fixture.dart';
import 'onboarding_session_preview.dart';
import 'onboarding_quality_preview.dart';

/// Internal host for the customer-facing ONB-01 to ONB-09 screens.
class OnboardingPreviewApp extends StatelessWidget {
  const OnboardingPreviewApp({
    super.key,
    this.startFirstLaunch = false,
    this.startProtected = false,
    this.startPolicies = false,
    this.startPermissions = false,
    this.startSessionQa = false,
  });
  final bool startFirstLaunch;
  final bool startProtected;
  final bool startPolicies;
  final bool startPermissions;
  final bool startSessionQa;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Bateriku Onboarding Preview',
    theme: BaterikuTheme.verifiedLight,
    home: _ScenarioLauncher(
      startFirstLaunch: startFirstLaunch,
      startProtected: startProtected,
      startPolicies: startPolicies,
      startPermissions: startPermissions,
      startSessionQa: startSessionQa,
    ),
  );
}

class _ScenarioLauncher extends StatefulWidget {
  const _ScenarioLauncher({
    required this.startFirstLaunch,
    required this.startProtected,
    required this.startPolicies,
    required this.startPermissions,
    required this.startSessionQa,
  });
  final bool startFirstLaunch;
  final bool startProtected;
  final bool startPolicies;
  final bool startPermissions;
  final bool startSessionQa;

  @override
  State<_ScenarioLauncher> createState() => _ScenarioLauncherState();
}

class _ScenarioLauncherState extends State<_ScenarioLauncher> {
  @override
  void initState() {
    super.initState();
    if (widget.startFirstLaunch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _open(OnboardingPreviewScenario.firstLaunch);
      });
    } else if (widget.startProtected) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openProtected(ProtectedPreviewScenario.returning);
      });
    } else if (widget.startPolicies) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openPolicyMenu();
      });
    } else if (widget.startPermissions) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openPermissionMenu();
      });
    } else if (widget.startSessionQa) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openSessionMenu();
      });
    }
  }

  void _openSessionMenu() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) => Scaffold(
        appBar: AppBar(
          title: const Text('Onboarding Preview'),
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
                  'ONB-09 · Session and Accessibility',
                  style: BaterikuTypography.headingCompact.toTextStyle(
                    color: BaterikuSemanticColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: BaterikuSpace.space16),
              for (final (label, screen) in <(String, Widget)>[
                for (final scenario in SessionPreviewScenario.values)
                  (
                    scenario.label,
                    OnboardingSessionPreview(scenario: scenario),
                  ),
                for (final scenario in OnboardingQualityScenario.values)
                  (
                    scenario.label,
                    OnboardingQualityPreview(scenario: scenario),
                  ),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: BaterikuSpace.space12),
                  child: BaterikuButton(
                    label: label,
                    variant: ButtonVariant.secondary,
                    onPressed: () => Navigator.of(context)
                        .push(MaterialPageRoute<void>(builder: (_) => screen)),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );

  void _openProtected(ProtectedPreviewScenario scenario) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OnboardingProtectedPreview(scenario: scenario),
      ),
    );
  }

  void _openProtectedMenu() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('ONB-06 · Protected actions')),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(BaterikuSpace.space16),
              children: [
                for (final scenario in ProtectedPreviewScenario.values)
                  Padding(
                    padding: const EdgeInsets.only(
                      bottom: BaterikuSpace.space12,
                    ),
                    child: BaterikuButton(
                      label: scenario.label,
                      variant: ButtonVariant.secondary,
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              OnboardingProtectedPreview(scenario: scenario),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openPolicyMenu() {
    final scenarios = <(String, Widget)>[
      (
        'Terms of Use · sign-up',
        const OnboardingPhonePreview(
          intent: OnboardingAuthIntent.createAccount,
          initialInput: OnboardingPhoneFixture.sampleNumber,
        ),
      ),
      (
        'Privacy Policy · login',
        const OnboardingPhonePreview(
          intent: OnboardingAuthIntent.signIn,
          initialInput: OnboardingPhoneFixture.sampleNumber,
        ),
      ),
      (
        'Policy destination unavailable',
        OnboardingPhonePreview(
          intent: OnboardingAuthIntent.createAccount,
          initialInput: OnboardingPhoneFixture.sampleNumber,
          policyNavigation: onboardingPolicyFixture(available: false),
        ),
      ),
      (
        'Partial or invalid phone number',
        const OnboardingPhonePreview(
          intent: OnboardingAuthIntent.createAccount,
          scenario: PhonePreviewScenario.invalid,
        ),
      ),
      (
        'Policy return · protected action',
        const OnboardingProtectedPreview(
          scenario: ProtectedPreviewScenario.returning,
        ),
      ),
    ];
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('ONB-07 · Policy links')),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(BaterikuSpace.space16),
              children: [
                for (final (label, screen) in scenarios)
                  Padding(
                    padding: const EdgeInsets.only(
                      bottom: BaterikuSpace.space12,
                    ),
                    child: BaterikuButton(
                      label: label,
                      variant: ButtonVariant.secondary,
                      onPressed: () => Navigator.of(
                        context,
                      ).push(MaterialPageRoute<void>(builder: (_) => screen)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openPermissionMenu() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('ONB-08 · Permissions')),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(BaterikuSpace.space16),
              children: [
                for (final scenario in PermissionPreviewScenario.values)
                  Padding(
                    padding: const EdgeInsets.only(
                      bottom: BaterikuSpace.space12,
                    ),
                    child: BaterikuButton(
                      label: scenario.label,
                      variant: ButtonVariant.secondary,
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              scenario ==
                                  PermissionPreviewScenario.protectedContext
                              ? OnboardingProtectedPreview(
                                  scenario: ProtectedPreviewScenario.returning,
                                  reviewPermissions: (context, session) async {
                                    final route = MaterialPageRoute<void>(
                                      builder: (_) =>
                                          OnboardingPermissionPreview(
                                            scenario: scenario,
                                            session: session,
                                          ),
                                    );
                                    await Navigator.of(context).push(route);
                                    await route.completed;
                                  },
                                )
                              : OnboardingPermissionPreview(scenario: scenario),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _open(OnboardingPreviewScenario scenario) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _ScenarioHost(scenario: scenario),
      ),
    );
  }

  void _openPhone(
    OnboardingAuthIntent intent, [
    PhonePreviewScenario scenario = PhonePreviewScenario.standard,
  ]) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            OnboardingPhonePreview(intent: intent, scenario: scenario),
      ),
    );
  }

  void _openOtp({
    OtpPreviewScenario scenario = OtpPreviewScenario.standard,
    bool returning = false,
    AppRoute? protectedDestination,
    ProfilePreviewScenario profileScenario = ProfilePreviewScenario.standard,
  }) {
    final phone = OnboardingPhoneFixture.malaysia;
    final fixture = OnboardingOtpFixture(
      request: (
        countryId: phone.id,
        dialCode: phone.dialCode,
        nationalNumber: OnboardingPhoneFixture.sampleNumber,
        intent: returning
            ? OnboardingAuthIntent.signIn
            : OnboardingAuthIntent.createAccount,
      ),
      customer: returning
          ? const OtpReturningCustomer(OnboardingOtpFixture.accountId)
          : const OtpNewCustomer(),
      scenario: scenario,
    );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OnboardingOtpPreview(
          fixture: fixture,
          protectedDestination: protectedDestination,
          profileScenario: profileScenario,
          onChangeNumber: protectedDestination == null
              ? (context) => Navigator.of(context).pushReplacement(
                  MaterialPageRoute<void>(
                    builder: (_) => OnboardingPhonePreview(
                      intent: returning
                          ? OnboardingAuthIntent.signIn
                          : OnboardingAuthIntent.createAccount,
                      scenario: PhonePreviewScenario.correctedNumber,
                    ),
                  ),
                )
              : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Onboarding Preview'),
      backgroundColor: BaterikuLightColors.surfaceBase,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: BaterikuSpace.space8),
          child: BaterikuButton(
            label: 'ONB-06',
            variant: ButtonVariant.secondary,
            onPressed: _openProtectedMenu,
          ),
        ),
      ],
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(BaterikuSpace.space16),
        children: [
          BaterikuButton(
            label: 'ONB-09 · Session and Accessibility',
            variant: ButtonVariant.secondary,
            onPressed: _openSessionMenu,
          ),
          const SizedBox(height: BaterikuSpace.space12),
          BaterikuButton(
            label: 'ONB-08 · Permissions',
            variant: ButtonVariant.secondary,
            onPressed: _openPermissionMenu,
          ),
          const SizedBox(height: BaterikuSpace.space12),
          BaterikuButton(
            label: 'ONB-07 · Policy links',
            variant: ButtonVariant.secondary,
            onPressed: _openPolicyMenu,
          ),
          const SizedBox(height: BaterikuSpace.space16),
          Text(
            'ONB-02 · Phone Number Entry',
            style: BaterikuTypography.headingCompact.toTextStyle(
              color: BaterikuSemanticColors.textPrimary,
            ),
          ),
          const SizedBox(height: BaterikuSpace.space16),
          BaterikuButton(
            label: 'Sign-up phone entry',
            variant: ButtonVariant.secondary,
            onPressed: () => _openPhone(OnboardingAuthIntent.createAccount),
          ),
          const SizedBox(height: BaterikuSpace.space12),
          BaterikuButton(
            label: 'Sign-in phone entry',
            variant: ButtonVariant.secondary,
            onPressed: () => _openPhone(OnboardingAuthIntent.signIn),
          ),
          const SizedBox(height: BaterikuSpace.space12),
          for (final scenario in PhonePreviewScenario.values.where(
            (scenario) =>
                scenario != PhonePreviewScenario.standard &&
                scenario != PhonePreviewScenario.correctedNumber &&
                scenario != PhonePreviewScenario.timeout,
          ))
            Padding(
              padding: const EdgeInsets.only(bottom: BaterikuSpace.space12),
              child: BaterikuButton(
                label: scenario.label,
                variant: ButtonVariant.secondary,
                onPressed: () =>
                    _openPhone(OnboardingAuthIntent.createAccount, scenario),
              ),
            ),
          const SizedBox(height: BaterikuSpace.space16),
          Text(
            'ONB-01 · Session and entry routing',
            style: BaterikuTypography.headingCompact.toTextStyle(
              color: BaterikuSemanticColors.textPrimary,
            ),
          ),
          const SizedBox(height: BaterikuSpace.space16),
          for (final scenario in OnboardingPreviewScenario.values)
            Padding(
              padding: const EdgeInsets.only(bottom: BaterikuSpace.space12),
              child: BaterikuButton(
                label: scenario.label,
                onPressed: () => _open(scenario),
                variant: ButtonVariant.secondary,
              ),
            ),
          const SizedBox(height: BaterikuSpace.space16),
          Text(
            'ONB-03 · Verify OTP',
            style: BaterikuTypography.headingCompact.toTextStyle(
              color: BaterikuSemanticColors.textPrimary,
            ),
          ),
          const SizedBox(height: BaterikuSpace.space16),
          for (final (label, action) in <(String, VoidCallback)>[
            ('OTP · New customer', () => _openOtp()),
            ('OTP · Returning customer', () => _openOtp(returning: true)),
            (
              'OTP · Protected booking',
              () => _openOtp(
                returning: true,
                protectedDestination: const AppRoute.batteryPurchase((
                  draftId: 'fixture-draft-01',
                  vehicleId: 'fixture-vehicle-01',
                )),
              ),
            ),
            for (final scenario in const [
              OtpPreviewScenario.expired,
              OtpPreviewScenario.deliveryFailed,
              OtpPreviewScenario.verifyLoading,
              OtpPreviewScenario.resendLoading,
              OtpPreviewScenario.locked,
            ])
              (scenario.label, () => _openOtp(scenario: scenario)),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: BaterikuSpace.space12),
              child: BaterikuButton(
                label: label,
                variant: ButtonVariant.secondary,
                onPressed: action,
              ),
            ),
          const SizedBox(height: BaterikuSpace.space16),
          Text(
            'ONB-04 · OTP recovery',
            style: BaterikuTypography.headingCompact.toTextStyle(
              color: BaterikuSemanticColors.textPrimary,
            ),
          ),
          const SizedBox(height: BaterikuSpace.space16),
          for (final returning in [false, true]) ...[
            Text(
              returning ? 'Login recovery' : 'Sign-up recovery',
              style: BaterikuTypography.headingCompact.toTextStyle(
                color: BaterikuSemanticColors.textPrimary,
              ),
            ),
            const SizedBox(height: BaterikuSpace.space12),
            for (final scenario in const [
              OtpPreviewScenario.deliveryFailed,
              OtpPreviewScenario.expired,
              OtpPreviewScenario.locked,
              OtpPreviewScenario.resendAvailable,
              OtpPreviewScenario.resendConfirmed,
              OtpPreviewScenario.resendRetry,
              OtpPreviewScenario.resendLoading,
              OtpPreviewScenario.lockedUnavailable,
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: BaterikuSpace.space12),
                child: BaterikuButton(
                  label:
                      '${returning ? 'Login' : 'Sign-up'} · ${scenario == OtpPreviewScenario.locked ? 'Attempt limit reached' : scenario.label.replaceFirst('OTP · ', '')}',
                  variant: ButtonVariant.secondary,
                  onPressed: () =>
                      _openOtp(scenario: scenario, returning: returning),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(bottom: BaterikuSpace.space12),
              child: BaterikuButton(
                label:
                    '${returning ? 'Login' : 'Sign-up'} · Corrected phone number',
                variant: ButtonVariant.secondary,
                onPressed: () => _openPhone(
                  returning
                      ? OnboardingAuthIntent.signIn
                      : OnboardingAuthIntent.createAccount,
                  PhonePreviewScenario.correctedNumber,
                ),
              ),
            ),
          ],
          const SizedBox(height: BaterikuSpace.space16),
          Text(
            'ONB-05 · Personal Information',
            style: BaterikuTypography.headingCompact.toTextStyle(
              color: BaterikuSemanticColors.textPrimary,
            ),
          ),
          const SizedBox(height: BaterikuSpace.space16),
          for (final scenario in ProfilePreviewScenario.values.where(
            (scenario) => scenario != ProfilePreviewScenario.timeout,
          ))
            Padding(
              padding: const EdgeInsets.only(bottom: BaterikuSpace.space12),
              child: BaterikuButton(
                label: scenario.label,
                variant: ButtonVariant.secondary,
                onPressed: () => _openOtp(profileScenario: scenario),
              ),
            ),
          BaterikuButton(
            label: 'Profile · Protected booking',
            variant: ButtonVariant.secondary,
            onPressed: () => _openOtp(
              profileScenario: ProfilePreviewScenario.filled,
              protectedDestination: const AppRoute.batteryPurchase((
                draftId: 'fixture-draft-01',
                vehicleId: 'fixture-vehicle-01',
              )),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ScenarioHost extends StatefulWidget {
  const _ScenarioHost({required this.scenario});
  final OnboardingPreviewScenario scenario;

  @override
  State<_ScenarioHost> createState() => _ScenarioHostState();
}

class _ScenarioHostState extends State<_ScenarioHost> {
  late final fixture = OnboardingPreviewFixture(widget.scenario);

  @override
  void dispose() {
    fixture.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => OnboardingEntry(
    controller: fixture.controller,
    welcomeLayout: widget.scenario == OnboardingPreviewScenario.wideWelcome
        ? OnboardingWelcomeLayout.wideReference
        : OnboardingWelcomeLayout.standard,
    buildSignedInHome: (context) => _Handoff(
      title: 'Signed-in Home handoff',
      message: 'The fixture session is confirmed. The Homepage module is a later milestone.',
      actionLabel: 'Manual location handoff',
      onAction: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => OnboardingPermissionPreview(
            title: 'Manual location handoff',
            scenario: PermissionPreviewScenario.manual,
            session: fixture.controller.session,
          ),
        ),
      ),
    ),
    openAuth: (context, intent) async {
      final attempt = fixture.controller.activeAttempt;
      if (attempt == null) return;
      final result = await Navigator.of(context).push<String>(
        MaterialPageRoute(
          builder: (_) => OnboardingPhonePreview(
            intent: intent,
            returnToEntryHost: true,
            protectedSession: fixture.session,
            showSignedInConfirmation: true,
          ),
        ),
      );
      if (mounted && result != null) {
        await fixture.controller.completeSignIn(result, attempt: attempt);
      }
    },
  );
}

class _Handoff extends StatelessWidget {
  const _Handoff({
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(BaterikuSpace.space16),
        children: [
          Text(message),
          const SizedBox(height: BaterikuSpace.space16),
          if (actionLabel case final label?)
            BaterikuButton(label: label, onPressed: onAction),
          const SizedBox(height: BaterikuSpace.space12),
          BaterikuButton(
            label: 'Back',
            variant: ButtonVariant.secondary,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    ),
  );
}
