import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/assets/bateriku_assets.dart';
import '../../../design_system/theme/bateriku_theme.dart';
import '../../../design_system/tokens/bateriku_tokens.dart';
import '../../../design_system/widgets/bateriku_app_header.dart';
import '../../../design_system/widgets/bateriku_button.dart';

enum OnboardingSignInGateKind { notifications, vehicle }

/// F07 / Your notifications (285:4117) and F08 / Your vehicle (285:4156).
/// The caller owns the intended destination and cancellation.
class OnboardingSignInGate extends StatelessWidget {
  const OnboardingSignInGate({
    super.key,
    required this.kind,
    required this.onSignIn,
    required this.onCancel,
  });

  final OnboardingSignInGateKind kind;
  final VoidCallback? onSignIn;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final notifications = kind == OnboardingSignInGateKind.notifications;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: BaterikuSemanticColors.surfaceCanvas,
        body: SafeArea(
          child: Column(
            children: [
              OnboardingProtectedHeader(
                title: notifications ? 'Your notifications' : 'Your vehicle',
                onBack: onCancel,
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(BaterikuSpace.space16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: BaterikuSpace.space16,
                    children: [
                      if (notifications)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: SizedBox.square(
                            dimension: BaterikuComponentSizes
                                .statusIllustrationMinimum,
                            child: SvgPicture.asset(
                              BaterikuAssets.protectedIllustration,
                              excludeFromSemantics: true,
                            ),
                          ),
                        ),
                      Semantics(
                        header: true,
                        child: Text(
                          notifications
                              ? 'Sign in to see your notifications'
                              : 'Sign in to save your vehicle',
                          style: BaterikuTypography.headingCompact.toTextStyle(
                            color: BaterikuSemanticColors.textPrimary,
                          ),
                        ),
                      ),
                      Text(
                        notifications ? 'Access updates for your account.' : 'Keep your vehicle details and reminders in one place.',
                        style: BaterikuTypography.bodyComfortable.toTextStyle(
                          color: BaterikuSemanticColors.textPrimary,
                        ),
                      ),
                      BaterikuButton(label: 'Sign in', onPressed: onSignIn),
                      BaterikuButton(
                        label: 'Not now',
                        variant: ButtonVariant.secondary,
                        onPressed: onCancel,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The approved 20/28 screen title and shared 48 px Back action. The shared
/// compact header has a different title treatment and remains unchanged.
class OnboardingProtectedHeader extends StatelessWidget {
  const OnboardingProtectedHeader({
    super.key,
    required this.title,
    required this.onBack,
  });

  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: BaterikuSpace.space16,
      vertical: BaterikuSpace.space8,
    ),
    child: Row(
      spacing: BaterikuSpace.space8,
      children: [
        BaterikuHeaderAction(
          kind: BaterikuHeaderActionKind.back,
          onPressed: onBack,
        ),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: BaterikuTypography.headingCompact.toTextStyle(
                color: BaterikuSemanticColors.textPrimary,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
