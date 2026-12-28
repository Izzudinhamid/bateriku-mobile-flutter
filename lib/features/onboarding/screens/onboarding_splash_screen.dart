import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/assets/bateriku_assets.dart';
import '../../../design_system/tokens/bateriku_tokens.dart';

/// Figma Splash Screen 514:23277. The caller supplies session resolution.
class OnboardingSplashScreen extends StatelessWidget {
  const OnboardingSplashScreen({super.key});

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: Scaffold(
      backgroundColor: BaterikuOnboardingColors.introBackground,
      body: SafeArea(
        child: Semantics(
          label: 'Bateriku. Checking session.',
          liveRegion: true,
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: SvgPicture.asset(
                    BaterikuAssets.baterikuMarkPrimary,
                    width: BaterikuComponentSizes.onboardingSplashMarkExtent,
                    height: BaterikuComponentSizes.onboardingSplashMarkExtent,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: BaterikuSpace.space12),
                child: SizedBox(
                  height: BaterikuComponentSizes.fieldBaselineHeight,
                  child: Center(
                    child: SvgPicture.asset(
                      BaterikuAssets.baterikuWordmarkGreenLight,
                      width:
                          BaterikuComponentSizes.onboardingSplashWordmarkWidth,
                      excludeFromSemantics: true,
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
