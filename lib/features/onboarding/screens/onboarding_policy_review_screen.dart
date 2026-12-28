import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/theme/bateriku_theme.dart';
import '../../../design_system/tokens/bateriku_tokens.dart';
import '../../../design_system/widgets/bateriku_app_header.dart';
import '../../../design_system/widgets/bateriku_stacked_footer.dart';

/// Terms review (Figma 674:2517) and the approved policy-return recovery shell.
/// The host supplies content and opens the appropriate destination.
class OnboardingPolicyReviewScreen extends StatelessWidget {
  const OnboardingPolicyReviewScreen({
    super.key,
    required this.title,
    required this.content,
    this.unavailable = false,
  });

  final String title;
  final String content;
  final bool unavailable;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.dark,
    child: Scaffold(
      backgroundColor: BaterikuLightColors.surfaceBase,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: SizedBox(
                height: BaterikuComponentSizes.onboardingWelcomeHeaderHeight,
                child: Padding(
                  padding: const EdgeInsets.only(left: BaterikuSpace.space4),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: BaterikuHeaderAction(
                      kind: BaterikuHeaderActionKind.back,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ),
              ),
            ),
            SliverFillRemaining(
              hasScrollBody: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      BaterikuSpace.space16,
                      BaterikuSpace.space4,
                      BaterikuSpace.space16,
                      BaterikuSpace.space16,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: BaterikuComponentSizes.onboardingTermsGap,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            title,
                            style: BaterikuTypography.headingScreen.toTextStyle(
                              color: BaterikuSemanticColors.textPrimary,
                            ),
                          ),
                        ),
                        Semantics(
                          liveRegion: unavailable,
                          child: Text(
                            content,
                            style: BaterikuTypography.bodyInput.toTextStyle(
                              color: BaterikuSemanticColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  BaterikuStackedFooter(
                    primary: BaterikuFooterAction(
                      label: 'Back to phone number',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
