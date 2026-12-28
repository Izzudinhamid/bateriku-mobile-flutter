import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/tokens/bateriku_tokens.dart';
import '../../../design_system/widgets/bateriku_feedback.dart';
import '../../../design_system/widgets/bateriku_stacked_footer.dart';
import 'onboarding_sign_in_gate.dart';

/// Home · Session expired (932:2726). No prior-account data is accepted.
class OnboardingSessionExpiredScreen extends StatelessWidget {
  const OnboardingSessionExpiredScreen({
    super.key,
    required this.onSignIn,
    required this.onContinueAsGuest,
  });

  final VoidCallback? onSignIn;
  final VoidCallback onContinueAsGuest;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.dark,
    child: Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: BaterikuSemanticColors.surfaceCanvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            OnboardingProtectedHeader(title: 'Home', onBack: onContinueAsGuest),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: BaterikuSpace.space16,
                          ),
                          child: BaterikuNotice(
                            kind: BaterikuNoticeKind.warning,
                            title: 'Sign in again',
                            message: 'Your session ended. Sign in to access your saved vehicles and orders.',
                            liveRegion: true,
                          ),
                        ),
                        BaterikuStackedFooter(
                          topPadding: BaterikuSpace.space16,
                          primary: BaterikuFooterAction(
                            label: 'Sign in',
                            onPressed: onSignIn,
                          ),
                          secondary: BaterikuFooterAction(
                            label: 'Continue as guest',
                            onPressed: onContinueAsGuest,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
