import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/assets/bateriku_assets.dart';
import '../../../design_system/theme/bateriku_theme.dart';
import '../../../design_system/tokens/bateriku_tokens.dart';
import '../../../design_system/widgets/bateriku_app_header.dart';
import '../../../design_system/widgets/bateriku_stacked_footer.dart';

/// The wide artwork specimen has no approved breakpoint. The caller chooses
/// the verified layout; both adapt to the actual viewport and text size.
enum OnboardingWelcomeLayout { standard, wideReference }

/// Figma 667:2255 and 1443:2627.
class OnboardingWelcomeScreen extends StatelessWidget {
  const OnboardingWelcomeScreen({
    super.key,
    required this.onBack,
    required this.onCreateAccount,
    required this.onSignIn,
    this.layout = OnboardingWelcomeLayout.standard,
  });

  final VoidCallback onBack;
  final VoidCallback onCreateAccount;
  final VoidCallback onSignIn;
  final OnboardingWelcomeLayout layout;

  @override
  Widget build(BuildContext context) {
    final wide = layout == OnboardingWelcomeLayout.wideReference;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: BaterikuLightColors.surfaceBase,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: BaterikuComponentSizes.onboardingWelcomeHeaderHeight,
                child: Padding(
                  padding: EdgeInsets.only(
                    left: wide ? BaterikuSpace.space8 : BaterikuSpace.space4,
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: BaterikuHeaderAction(
                      kind: BaterikuHeaderActionKind.back,
                      onPressed: onBack,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    BaterikuSpace.space16,
                    wide
                        ? BaterikuComponentSizes.onboardingWideContentInset
                        : BaterikuComponentSizes.onboardingWelcomeContentInset,
                    BaterikuSpace.space16,
                    BaterikuSpace.space24,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: wide
                        ? BaterikuSpace.space20
                        : BaterikuSpace.space16,
                    children: [
                      SvgPicture.asset(
                        BaterikuAssets.baterikuWordmarkGreenDark,
                        width: BaterikuComponentSizes
                            .onboardingWelcomeWordmarkWidth,
                        height: BaterikuComponentSizes
                            .onboardingWelcomeWordmarkHeight,
                        excludeFromSemantics: true,
                      ),
                      Semantics(
                        header: true,
                        child: Text(
                          'Welcome to Bateriku',
                          style: BaterikuTypography.headingLarge.toTextStyle(
                            color: BaterikuSemanticColors.textPrimary,
                          ),
                        ),
                      ),
                      if (wide)
                        Padding(
                          padding: const EdgeInsets.only(
                            top: BaterikuSpace.space12,
                          ),
                          child: Center(
                            child: Image.asset(
                              BaterikuAssets.onboardingWelcomeHero,
                              width: BaterikuComponentSizes
                                  .onboardingWideHeroExtent,
                              excludeFromSemantics: true,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              BaterikuStackedFooter(
                primary: BaterikuFooterAction(
                  label: 'Create an account',
                  onPressed: onCreateAccount,
                ),
                secondary: BaterikuFooterAction(
                  label: 'Sign in',
                  onPressed: onSignIn,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
