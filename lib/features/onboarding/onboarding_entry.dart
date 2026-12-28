import 'package:material_ui/material_ui.dart';

import '../../app/navigation/app_route.dart';
import '../../design_system/assets/bateriku_assets.dart';
import '../../design_system/tokens/bateriku_tokens.dart';
import '../../design_system/widgets/bateriku_feedback_state.dart';
import 'screens/onboarding_splash_screen.dart';
import 'screens/onboarding_walkthrough_screen.dart';
import 'screens/onboarding_welcome_screen.dart';
import 'state/onboarding_entry_controller.dart';
import 'state/onboarding_protected_controller.dart';

/// Composes ONB-01 screens. The containing application supplies Auth and Home
/// destinations. No feature depends on development preview fixtures.
class OnboardingEntry extends StatefulWidget {
  const OnboardingEntry({
    super.key,
    required this.controller,
    required this.buildSignedInHome,
    required this.openAuth,
    this.welcomeLayout = OnboardingWelcomeLayout.standard,
  });

  final OnboardingEntryController controller;
  final WidgetBuilder buildSignedInHome;
  final Future<void> Function(BuildContext, OnboardingAuthIntent) openAuth;
  final OnboardingWelcomeLayout welcomeLayout;

  @override
  State<OnboardingEntry> createState() => _OnboardingEntryState();
}

class _OnboardingEntryState extends State<OnboardingEntry> {
  bool _openingAuth = false;

  @override
  void initState() {
    super.initState();
    if (widget.controller.phase == OnboardingEntryPhase.splash) {
      widget.controller.start();
    }
  }

  Future<void> _openAuth(OnboardingAuthIntent intent) async {
    if (_openingAuth) return;
    _openingAuth = true;
    final navigation = widget.controller.navigation;
    ProtectedAuthAttempt? attempt;
    try {
      await navigation.open(const AppRoute.signIn(), returnFocus: intent.name);
      if (!mounted ||
          navigation.current.route.destination != AppDestination.signIn) {
        return;
      }
      attempt = widget.controller.activeAttempt;
      if (attempt == null) return;
      await widget.openAuth(context, intent);
    } finally {
      if (mounted &&
          attempt != null &&
          widget.controller.activeAttempt == attempt) {
        navigation.back();
      }
      _openingAuth = false;
    }
  }

  void _back() {
    if (!widget.controller.back()) Navigator.maybePop(context);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final controller = widget.controller;
      return PopScope(
        canPop: !controller.canGoBack,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) controller.back();
        },
        child: switch (controller.phase) {
          OnboardingEntryPhase.splash => const OnboardingSplashScreen(),
          OnboardingEntryPhase.walkthrough => OnboardingWalkthroughScreen(
            step: controller.step,
            onNext: controller.next,
          ),
          OnboardingEntryPhase.welcome => OnboardingWelcomeScreen(
            layout: widget.welcomeLayout,
            onBack: _back,
            onCreateAccount: () =>
                _openAuth(OnboardingAuthIntent.createAccount),
            onSignIn: () => _openAuth(OnboardingAuthIntent.signIn),
          ),
          OnboardingEntryPhase.signedInHome => widget.buildSignedInHome(
            context,
          ),
          OnboardingEntryPhase.recovery => Scaffold(
            backgroundColor: BaterikuLightColors.surfaceBase,
            body: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(BaterikuSpace.space16),
                  child: BaterikuFeedbackState(
                    variant: BaterikuFeedbackVariant.error,
                    title: 'Unable to check your session',
                    message: 'Please try again.',
                    symbolAsset: BaterikuAssets.feedbackErrorMark,
                    actionLabel: 'Retry',
                    onAction: controller.start,
                    liveRegion: true,
                  ),
                ),
              ),
            ),
          ),
        },
      );
    },
  );
}
