import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/assets/bateriku_assets.dart';
import '../../../design_system/theme/bateriku_theme.dart';
import '../../../design_system/tokens/bateriku_tokens.dart';
import '../../../design_system/widgets/bateriku_button.dart';

/// Figma 514:26676, 514:26722, 514:26692. Artwork-only exports preserve the
/// original clipping, photography, glow, and decorative marketing callouts.
class OnboardingWalkthroughScreen extends StatelessWidget {
  const OnboardingWalkthroughScreen({
    super.key,
    required this.step,
    required this.onNext,
  });

  final int step;
  final VoidCallback onNext;

  static const _pages = [
    (
      title: 'Less Worry.\nMore Journeys.',
      body: 'From servicing to insurance protection and roadside help, we’re here to make car ownership easier.',
    ),
    (
      title: 'On the Road,\nWe\'re By Your Side!',
      body: 'Drive with confidence knowing we’re always just a tap away!',
    ),
    (
      title: 'Trusted by Pros,\nFor Performance!',
      body: 'Reliable quality, consistent results built to keep you moving.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final page = _pages[step];
    // The 360 × 800 reference paints the road artwork beneath the actions.
    // On reduced viewports or enlarged text, keep the content scrollable and
    // clipped above the footer so labels and actions remain reachable.
    final roadBehindActions =
        step == 1 &&
        MediaQuery.sizeOf(context).height >=
            BaterikuComponentSizes.onboardingIntroReferenceHeight &&
        MediaQuery.textScalerOf(context)
                .scale(BaterikuTypography.bodyInput.fontSize) ==
            BaterikuTypography.bodyInput.fontSize;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: BaterikuOnboardingColors.introBackground,
        body: Stack(
          fit: StackFit.expand,
          children: [
            ExcludeSemantics(child: _WalkthroughBackground(step: step)),
            SafeArea(
              child: ClipRect(
                child: Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        key: ValueKey(step),
                        clipBehavior: roadBehindActions
                            ? Clip.none
                            : Clip.hardEdge,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                BaterikuSpace.space16,
                                BaterikuComponentSizes
                                    .onboardingIntroHeadingInset,
                                BaterikuSpace.space16,
                                0,
                              ),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minHeight: BaterikuComponentSizes
                                      .onboardingIntroHeadingBlockHeight,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Semantics(
                                      header: true,
                                      child: Text(
                                        page.title,
                                        style: BaterikuTypography.headingLarge
                                            .toTextStyle(
                                              color:
                                                  BaterikuPrimitiveColors.white,
                                            ),
                                      ),
                                    ),
                                    const SizedBox(
                                      height: BaterikuSpace.space16,
                                    ),
                                    Text(
                                      page.body,
                                      style: BaterikuTypography.bodyInput
                                          .toTextStyle(
                                            color: BaterikuOnboardingColors
                                                .introBody,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (step == 1)
                              Image.asset(
                                BaterikuAssets.onboardingSecondArt,
                                fit: BoxFit.fitWidth,
                                semanticLabel: 'We Pickup & Deliver to you!',
                              )
                            else if (step == 2)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: BaterikuSpace.space16,
                                ),
                                child: Image.asset(
                                  BaterikuAssets.onboardingThirdArt,
                                  fit: BoxFit.fitWidth,
                                  semanticLabel: '6+ Services Available. Repairs By Expert.',
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        BaterikuSpace.space24,
                        0,
                        BaterikuSpace.space24,
                        BaterikuSpace.space8,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _WalkthroughIndicator(step: step),
                          const SizedBox(width: BaterikuSpace.space16),
                          Flexible(
                            child: SizedBox(
                              width: BaterikuComponentSizes
                                  .onboardingIntroButtonWidth,
                              child: BaterikuButton(
                                label: step == 2 ? 'Let’s get started' : 'Next',
                                onPressed: onNext,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WalkthroughBackground extends StatelessWidget {
  const _WalkthroughBackground({required this.step});
  final int step;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // Source bounds are artwork render extents, including blurred pixels.
      final width = constraints.maxWidth;
      final height = constraints.maxHeight;
      return Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          if (step == 0)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Image.asset(
                BaterikuAssets.onboardingFirstArt,
                fit: BoxFit.fitWidth,
              ),
            )
          else if (step == 1)
            Positioned.fill(
              child: Image.asset(
                BaterikuAssets.onboardingSecondGlow,
                fit: BoxFit.cover,
              ),
            )
          else
            Positioned(
              top:
                  height *
                  BaterikuComponentSizes.onboardingThirdGlowRenderTop /
                  BaterikuComponentSizes.onboardingIntroReferenceHeight,
              width: width,
              child: Image.asset(
                BaterikuAssets.onboardingThirdGlow,
                fit: BoxFit.fitWidth,
              ),
            ),
        ],
      );
    },
  );
}

class _WalkthroughIndicator extends StatelessWidget {
  const _WalkthroughIndicator({required this.step});
  final int step;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Page ${step + 1} of 3',
    liveRegion: true,
    child: Row(
      spacing: BaterikuSpace.space6,
      children: [
        for (var index = 0; index < 3; index++)
          Container(
            width: index == step
                ? BaterikuComponentSizes.onboardingIndicatorActiveWidth
                : BaterikuComponentSizes.onboardingIndicatorInactiveWidth,
            height: BaterikuComponentSizes.onboardingIndicatorHeight,
            decoration: BoxDecoration(
              color: index == step
                  ? BaterikuOnboardingColors.indicatorActive
                  : BaterikuOnboardingColors.indicatorInactive,
              borderRadius: const BorderRadius.all(
                Radius.circular(BaterikuRadius.radius16),
              ),
            ),
          ),
      ],
    ),
  );
}
