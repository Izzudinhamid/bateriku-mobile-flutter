import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../design_system/assets/bateriku_assets.dart';
import '../../design_system/theme/bateriku_theme.dart';
import '../../design_system/tokens/bateriku_tokens.dart';
import '../../design_system/widgets/bateriku_button.dart';
import '../../design_system/widgets/bateriku_control_action.dart';
import '../onboarding/screens/onboarding_sign_in_gate.dart';

enum HomePartner { woksop, bHero }

/// Only a destination explicitly validated by the host is passed to Home.
/// Production approval and external URL handling belong to the owner.
typedef HomePartnerOffer = ({HomePartner partner, Uri destination});

typedef HomeBranch = ({
  String id,
  String name,
  String area,
  String address,
  String photo,
});

/// HOME-10 branch discovery. The host supplies the approved branches.
class HomeDiscoverySection extends StatelessWidget {
  const HomeDiscoverySection({
    super.key,
    required this.branches,
    required this.onBranch,
  });

  final List<HomeBranch> branches;
  final ValueChanged<HomeBranch> onBranch;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: BaterikuSpace.space16,
    children: [
      if (branches.isNotEmpty) ...[
        Semantics(
          header: true,
          child: Text(
            'BGarage',
            style: BaterikuTypography.headingCompact.toTextStyle(),
          ),
        ),
        for (final branch in branches)
          Container(
            key: ValueKey('branch-${branch.id}'),
            padding: const EdgeInsets.all(BaterikuSpace.space16),
            decoration: BoxDecoration(
              color: BaterikuLightColors.surfaceBase,
              borderRadius: BorderRadius.circular(BaterikuRadius.radius16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: BaterikuSpace.space12,
              children: [
                Row(
                  spacing: BaterikuSpace.space12,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(
                        BaterikuRadius.radius8,
                      ),
                      child: Image.asset(
                        branch.photo,
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                        excludeFromSemantics: true,
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            branch.name,
                            style: BaterikuTypography.labelField.toTextStyle(),
                          ),
                          Text(
                            branch.area,
                            style: BaterikuTypography.captionDefault
                                .toTextStyle(
                                  color: BaterikuSemanticColors.textSecondary,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Semantics(
                  button: true,
                  label: 'View details for ${branch.name}',
                  onTap: () => onBranch(branch),
                  excludeSemantics: true,
                  child: BaterikuButton(
                    label: 'View details',
                    variant: ButtonVariant.secondary,
                    onPressed: () => onBranch(branch),
                  ),
                ),
              ],
            ),
          ),
      ],
    ],
  );
}

/// HOME-10 partner carousel. The exact H01 source has a 312 px card
/// within a 360 px viewport, 16 px end insets and a 12 px inter-card gap.
/// Keep the 20 px preview as the available width changes. The two cards
/// share their natural height so enlarged text remains readable.
class HomePartnerCarousel extends StatelessWidget {
  const HomePartnerCarousel({
    super.key,
    required this.offers,
    required this.onPartner,
  });

  final List<HomePartnerOffer> offers;
  final ValueChanged<HomePartnerOffer> onPartner;

  @override
  Widget build(BuildContext context) {
    final ordered = [
      for (final partner in HomePartner.values)
        ?offers.where((offer) => offer.partner == partner).firstOrNull,
    ];
    if (ordered.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final inset = BaterikuSpace.space16;
        final cardWidth =
            constraints.maxWidth - inset * (ordered.length == 1 ? 2 : 3);
        return SingleChildScrollView(
          key: const PageStorageKey('home-partner-carousel'),
          scrollDirection: Axis.horizontal,
          physics: const _PartnerSnapPhysics(),
          padding: const EdgeInsets.symmetric(
            horizontal: BaterikuSpace.space16,
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: BaterikuSpace.space12,
              children: [
                for (final offer in ordered)
                  SizedBox(
                    width: cardWidth,
                    child: _PartnerBanner(
                      key: ValueKey(offer.partner),
                      offer: offer,
                      onPressed: () => onPartner(offer),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The two-card viewport has exactly two resting offsets. Snap using the
/// platform spring, including the original trailing inset, without imposing
/// a fixed page height or a different inter-card gap at the last card.
class _PartnerSnapPhysics extends ScrollPhysics {
  const _PartnerSnapPhysics({super.parent});

  @override
  _PartnerSnapPhysics applyTo(ScrollPhysics? ancestor) =>
      _PartnerSnapPhysics(parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if (position.outOfRange ||
        position.minScrollExtent == position.maxScrollExtent ||
        (velocity <= 0 && position.pixels <= position.minScrollExtent) ||
        (velocity >= 0 && position.pixels >= position.maxScrollExtent)) {
      return super.createBallisticSimulation(position, velocity);
    }
    final tolerance = toleranceFor(position);
    final midpoint = (position.minScrollExtent + position.maxScrollExtent) / 2;
    final target = velocity.abs() > tolerance.velocity
        ? (velocity > 0 ? position.maxScrollExtent : position.minScrollExtent)
        : (position.pixels >= midpoint
              ? position.maxScrollExtent
              : position.minScrollExtent);
    if ((target - position.pixels).abs() <= tolerance.distance) return null;
    return ScrollSpringSimulation(
      spring,
      position.pixels,
      target,
      velocity,
      tolerance: tolerance,
    );
  }
}

class _PartnerBanner extends StatelessWidget {
  const _PartnerBanner({
    super.key,
    required this.offer,
    required this.onPressed,
  });
  final HomePartnerOffer offer;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final woksop = offer.partner == HomePartner.woksop;
    // These two feature-specific paints and the 22/25 headline treatment
    // are from the approved partner banner instance, not new global tokens.
    final headline = BaterikuTypography.headingCompact
        .toTextStyle(color: const Color(0xFF111720))
        .copyWith(fontSize: 22, fontWeight: FontWeight.w700, height: 25 / 22);
    return BaterikuControlAction(
      onActivate: onPressed,
      builder: (context, focused) => Semantics(
        button: true,
        label: woksop
            ? 'Woksop by Bateriku, Visit our website'
            : 'BHero, Register as BHero',
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 165),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: BaterikuLightColors.surfaceBase,
              borderRadius: BorderRadius.circular(BaterikuRadius.radius16),
              border: Border.all(
                color: focused
                    ? BaterikuSemanticColors.borderFocus
                    : const Color(0xFFE4E8E6),
                width: focused
                    ? BaterikuStroke.stroke2
                    : BaterikuStroke.stroke1,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: BaterikuSpace.space16,
                vertical: BaterikuSpace.space12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: woksop
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.spaceBetween,
                spacing: woksop ? BaterikuSpace.space6 : 0,
                children: [
                  SizedBox(
                    height: 24,
                    child: woksop ? const _WoksopBrand() : const _BHeroBrand(),
                  ),
                  if (woksop)
                    Text.rich(
                      TextSpan(
                        style: headline,
                        children: const [
                          TextSpan(text: 'Start run your workshop'),
                          TextSpan(
                            text: ' better',
                            style: TextStyle(color: Color(0xFFF56A00)),
                          ),
                        ],
                      ),
                    )
                  else
                    Text('Help driver get moving again', style: headline),
                  Text(
                    woksop
                        ? 'seamless workshop management software for automotive service businesses'
                        : 'Join our BHero network. Share your personal and vehicle details for review.',
                    style: BaterikuTypography.captionDefault
                        .toTextStyle(color: BaterikuSemanticColors.textPrimary)
                        .copyWith(height: 16 / 12),
                  ),
                  Text(
                    woksop ? 'Visit our website →' : 'Register as BHero →',
                    style: BaterikuTypography.labelSmall.toTextStyle(
                      color: BaterikuSemanticColors.borderFocus,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The original instance locally overrides the wordmark paint. Render its
/// verified SVG layers at the exact Figma positions within the 135 × 20
/// lockup, avoiding the opaque canvas background of the whole-node export.
class _BHeroBrand extends StatelessWidget {
  const _BHeroBrand();

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: SizedBox(
      width: 135,
      height: 20,
      child: Stack(
        children: [
          Positioned(
            left: 22.785,
            top: 4.357,
            child: SvgPicture.asset(
              BaterikuAssets.homeBheroWordmark,
              excludeFromSemantics: true,
            ),
          ),
          Positioned(
            left: 2,
            top: 1.349,
            child: SvgPicture.asset(
              BaterikuAssets.homeBheroMarkBackground,
              excludeFromSemantics: true,
            ),
          ),
          Positioned(
            left: 6.444,
            top: 4.381,
            child: SvgPicture.asset(
              BaterikuAssets.homeBheroMarkForeground,
              excludeFromSemantics: true,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Figma clips the existing 84 × 24 source wordmark to 18 px and supplies
/// the new 6 px attribution as actual text inside the 24 px brand lockup.
class _WoksopBrand extends StatelessWidget {
  const _WoksopBrand();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: 84,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRect(
            child: Align(
              alignment: Alignment.topCenter,
              heightFactor: 18 / 24,
              child: Image.asset(
                BaterikuAssets.homeWoksopLogo,
                width: 84,
                height: 24,
                fit: BoxFit.contain,
              ),
            ),
          ),
          Text(
            'by Bateriku',
            textScaler: TextScaler.noScaling,
            style: BaterikuTypography.labelSmall
                .toTextStyle(color: BaterikuSemanticColors.textPrimary)
                .copyWith(fontSize: 6, height: 1),
          ),
        ],
      ),
    ),
  );
}

/// F13–F16. The host controls the three actions and whether each is enabled.
class HomeGarageDetailsScreen extends StatelessWidget {
  const HomeGarageDetailsScreen({
    super.key,
    required this.branch,
    this.onBook,
    this.onDirections,
    this.onCall,
  });

  final HomeBranch branch;
  final VoidCallback? onBook, onDirections, onCall;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: BaterikuSemanticColors.surfaceCanvas,
    body: SafeArea(
      child: Column(
        children: [
          OnboardingProtectedHeader(
            title: 'Garage details',
            onBack: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(BaterikuSpace.space16),
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(BaterikuRadius.radius16),
                  child: Image.asset(
                    branch.photo,
                    width: double.infinity,
                    height: 120,
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                  ),
                ),
                const SizedBox(height: BaterikuSpace.space16),
                Text(
                  branch.name,
                  style: BaterikuTypography.headingCompact.toTextStyle(),
                ),
                const SizedBox(height: BaterikuSpace.space16),
                Text(
                  branch.address,
                  style: BaterikuTypography.bodyComfortable.toTextStyle(),
                ),
                const SizedBox(height: BaterikuSpace.space16),
                BaterikuButton(label: 'Book service', onPressed: onBook),
                const SizedBox(height: BaterikuSpace.space16),
                BaterikuButton(
                  label: 'Directions',
                  variant: ButtonVariant.secondary,
                  onPressed: onDirections,
                ),
                const SizedBox(height: BaterikuSpace.space16),
                BaterikuButton(
                  label: 'Call garage',
                  variant: ButtonVariant.secondary,
                  onPressed: onCall,
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
