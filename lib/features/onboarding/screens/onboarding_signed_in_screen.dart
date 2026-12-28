import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/assets/bateriku_assets.dart';
import '../../../design_system/theme/bateriku_theme.dart';
import '../../../design_system/tokens/bateriku_tokens.dart';
import '../../../design_system/widgets/bateriku_stacked_footer.dart';

/// Account ready · Signed in, Figma 667:2298. The host owns the confirmed
/// account and destination; this screen presents its acknowledgment.
class OnboardingSignedInScreen extends StatelessWidget {
  const OnboardingSignedInScreen({super.key, required this.onContinue});

  final VoidCallback? onContinue;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.dark,
    child: PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: BaterikuLightColors.surfaceBase,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    BaterikuSpace.space16,
                    BaterikuComponentSizes.onboardingSignedInContentTop,
                    BaterikuSpace.space16,
                    BaterikuSpace.space16,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: BaterikuSpace.space16,
                    children: [
                      SizedBox.square(
                        dimension: BaterikuComponentSizes
                            .onboardingSignedInIllustrationExtent,
                        // The 96 px instance (667:2309) retains the original
                        // 120 px top-left artwork frame (163:621). Its visible
                        // artwork can extend into the surrounding 16 px gap.
                        child: OverflowBox(
                          alignment: Alignment.topLeft,
                          minWidth:
                              BaterikuComponentSizes.statusIllustrationMinimum,
                          maxWidth:
                              BaterikuComponentSizes.statusIllustrationMinimum,
                          minHeight:
                              BaterikuComponentSizes.statusIllustrationMinimum,
                          maxHeight:
                              BaterikuComponentSizes.statusIllustrationMinimum,
                          child: SvgPicture.asset(
                            BaterikuAssets.successIllustration,
                            excludeFromSemantics: true,
                          ),
                        ),
                      ),
                      Semantics(
                        header: true,
                        liveRegion: true,
                        child: Text(
                          'You’re signed in',
                          style: BaterikuTypography.headingLarge.toTextStyle(
                            color: BaterikuSemanticColors.textPrimary,
                          ),
                        ),
                      ),
                      Text(
                        'Your Bateriku account is ready to use.',
                        style: BaterikuTypography.bodyInput.toTextStyle(
                          color: BaterikuSemanticColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              BaterikuStackedFooter(
                primary: BaterikuFooterAction(
                  label: 'Continue to Home',
                  onPressed: onContinue,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
