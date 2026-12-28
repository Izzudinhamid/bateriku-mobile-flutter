import 'package:material_ui/material_ui.dart';

import '../../app/navigation/app_route.dart';
import '../../design_system/assets/bateriku_assets.dart';
import '../../design_system/theme/bateriku_theme.dart';
import '../../design_system/tokens/bateriku_tokens.dart';
import '../../design_system/widgets/bateriku_control_action.dart';
import '../../design_system/widgets/bateriku_navigation.dart';

/// The labels and exported original artwork are from the approved Home
/// categories (386:2142, 386:2177, 386:2220). Capability is supplied by the host.
enum HomeService {
  batteryPurchase(
    'Battery Purchase',
    BaterikuAssets.homeBatteryPurchase,
    HomeCategory.roadside,
  ),
  jumpstart('Jumpstart', BaterikuAssets.homeJumpstart, HomeCategory.roadside),
  fuelTopUp('Fuel Top Up', BaterikuAssets.homeFuelTopUp, HomeCategory.roadside),
  tyreAssistance(
    'Tyre Assistance',
    BaterikuAssets.homeTyreAssistance,
    HomeCategory.roadside,
  ),
  towing('Towing', BaterikuAssets.homeTowing, HomeCategory.roadside),
  locksmith(
    'Car Locksmith',
    BaterikuAssets.homeCarLocksmith,
    HomeCategory.roadside,
  ),
  periodical(
    'Periodical Service',
    BaterikuAssets.homePeriodicalService,
    HomeCategory.carServices,
  ),
  aircond(
    'Aircond Service',
    BaterikuAssets.homeAircondService,
    HomeCategory.carServices,
  ),
  engineLight(
    'Engine Light On',
    BaterikuAssets.homeEngineLightOn,
    HomeCategory.carServices,
  ),
  leaking(
    'Leaking Problem',
    BaterikuAssets.homeLeakingProblem,
    HomeCategory.carServices,
  ),
  aircondNotCool(
    'Aircond Not Cool',
    BaterikuAssets.homeAircondNotCool,
    HomeCategory.carServices,
  ),
  unknown(
    "I Don't Know",
    BaterikuAssets.homeUnknownProblem,
    HomeCategory.carServices,
  ),
  parking('Parking', BaterikuAssets.homeParking, HomeCategory.essential),
  insurance('Insurance', BaterikuAssets.homeInsurance, HomeCategory.essential),
  tng('TNG Top Up', BaterikuAssets.homeTngTopUp, HomeCategory.essential);

  const HomeService(this.label, this.artwork, this.category);
  final String label;
  final String artwork;
  final HomeCategory category;
}

class HomeServiceGrid extends StatelessWidget {
  const HomeServiceGrid({
    super.key,
    required this.category,
    required this.onCategory,
    required this.onService,
  });
  final HomeCategory category;
  final ValueChanged<HomeCategory> onCategory;
  final ValueChanged<HomeService> onService;

  @override
  Widget build(BuildContext context) {
    final services = HomeService.values
        .where((s) => s.category == category)
        .toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: BaterikuSpace.space12,
      children: [
        Semantics(
          header: true,
          child: Text(
            'How can we help?',
            style: BaterikuTypography.headingCompact.toTextStyle(
              color: BaterikuSemanticColors.textPrimary,
            ),
          ),
        ),
        Row(
          spacing: BaterikuSpace.space6,
          children: [
            for (final item in HomeCategory.values)
              Expanded(
                child: BaterikuTab(
                  label: switch (item) {
                    HomeCategory.roadside => 'Roadside',
                    HomeCategory.carServices => 'Car Services',
                    HomeCategory.essential => 'Essential',
                  },
                  variant: BaterikuTabVariant.home,
                  selected: item == category,
                  onSelected: () => onCategory(item),
                ),
              ),
          ],
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            // Figma rows are 3 × 102 px with 11 px clear gaps at width 328.
            // Reflow on narrow or enlarged layouts without fixed-height clipping.
            final scaled = MediaQuery.textScalerOf(context).scale(11);
            final columns = constraints.maxWidth < 280 || scaled > 17 ? 2 : 3;
            const gap = 11.0;
            final width =
                (constraints.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: BaterikuSpace.space12,
              children: [
                for (final service in services)
                  SizedBox(
                    width: width,
                    child: _HomeServiceTile(
                      service: service,
                      onPressed: () => onService(service),
                    ),
                  ),
              ],
            );
          },
        ),
        if (category == HomeCategory.essential)
          Text(
            'Services marked Coming Soon until booking is enabled.',
            style: BaterikuTypography.captionDefault.toTextStyle(
              color: BaterikuSemanticColors.textSecondary,
            ),
          ),
      ],
    );
  }
}

class _HomeServiceTile extends StatelessWidget {
  const _HomeServiceTile({required this.service, required this.onPressed});
  final HomeService service;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final roadside = service.category == HomeCategory.roadside;
    final essential = service.category == HomeCategory.essential;
    // Source icon well: 44px Roadside/Car Services; 36px Essential. Car and
    // Essential original PNGs have centered, unclipped 50px render bounds.
    final well = essential ? 36.0 : 44.0;
    final render = roadside ? 44.0 : 50.0;
    return BaterikuControlAction(
      onActivate: onPressed,
      builder: (context, focused) => Semantics(
        button: true,
        label: service.label,
        onTap: onPressed,
        excludeSemantics: true,
        child: Container(
          constraints: BoxConstraints(
            minHeight: essential
                ? 77
                : roadside
                ? 85
                : 101,
          ),
          padding: const EdgeInsets.all(BaterikuSpace.space8),
          decoration: BoxDecoration(
            color: BaterikuLightColors.surfaceBase,
            borderRadius: BorderRadius.circular(BaterikuRadius.radius12),
            border: Border.all(
              color: focused
                  ? BaterikuSemanticColors.borderFocus
                  : BaterikuNavigationColors.homeTabOutline,
              width: focused ? BaterikuStroke.stroke2 : BaterikuStroke.stroke1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 7,
            children: [
              SizedBox.square(
                dimension: well,
                child: OverflowBox(
                  minWidth: render,
                  maxWidth: render,
                  minHeight: render,
                  maxHeight: render,
                  child: Image.asset(
                    service.artwork,
                    width: render,
                    height: render,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
              Text(
                service.label,
                textAlign: TextAlign.center,
                // Source 11/16 semibold label is feature-local, separate from the shared Service Tile master.
                style: BaterikuTypography.captionEmphasis
                    .toTextStyle(color: BaterikuSemanticColors.textPrimary)
                    .copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      height: 16 / 11,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
