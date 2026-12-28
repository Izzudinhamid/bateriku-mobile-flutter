import 'dart:ui' show SemanticsRole;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../assets/bateriku_assets.dart';
import '../theme/bateriku_theme.dart';
import '../tokens/bateriku_tokens.dart';
import 'bateriku_control_action.dart';

enum BaterikuDestination {
  home('Home', BaterikuAssets.navHomeIcon),
  marketplace('Marketplace', BaterikuAssets.navMarketplaceIcon),
  vehicle('My Garage', BaterikuAssets.navVehicleIcon),
  account('Account', BaterikuAssets.navAccountIcon);

  const BaterikuDestination(this.defaultLabel, this.icon);

  final String defaultLabel;
  final String icon;
}

/// Renders the caller's current destination. A null selection shows only the
/// safe-area surface, for screens that hide navigation.
class BaterikuBottomNavigation extends StatelessWidget {
  const BaterikuBottomNavigation({
    super.key,
    required this.selected,
    required this.onSelected,
    this.labels = const {},
  });

  final BaterikuDestination? selected;
  final ValueChanged<BaterikuDestination> onSelected;
  final Map<BaterikuDestination, String> labels;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: BaterikuLightColors.surfaceBase,
      border: Border(
        top: BorderSide(color: BaterikuNavigationColors.navigationDivider),
      ),
    ),
    child: SafeArea(
      top: false,
      child: selected == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.fromLTRB(
                BaterikuSpace.space8,
                BaterikuSpace.space8,
                BaterikuSpace.space8,
                0,
              ),
              child: Semantics(
                role: SemanticsRole.tabBar,
                container: true,
                explicitChildNodes: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final destination in BaterikuDestination.values)
                      Expanded(child: _destination(destination)),
                  ],
                ),
              ),
            ),
    ),
  );

  Widget _destination(BaterikuDestination destination) {
    final active = destination == selected;
    final label = labels[destination] ?? destination.defaultLabel;
    void activate() {
      if (!active) onSelected(destination);
    }

    return BaterikuControlAction(
      onActivate: activate,
      builder: (context, _) => Semantics(
        role: SemanticsRole.tab,
        label: label,
        selected: active,
        onTap: activate,
        excludeSemantics: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: BaterikuComponentSizes.navItemHeight,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: BaterikuSpace.space4,
            children: [
              Container(
                width: BaterikuComponentSizes.navIndicatorWidth,
                height: BaterikuComponentSizes.navIndicatorHeight,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active
                      ? BaterikuNavigationColors.navigationSelectedSurface
                      : BaterikuLightColors.surfaceBase,
                  borderRadius: const BorderRadius.all(
                    Radius.circular(BaterikuRadius.radius999),
                  ),
                ),
                child: SvgPicture.asset(
                  destination.icon,
                  excludeFromSemantics: true,
                ),
              ),
              Text(
                label,
                textAlign: TextAlign.center,
                style: BaterikuTypography.bottomNavigationLabel.toTextStyle(
                  color: BaterikuSemanticColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum BaterikuTabVariant { shared, home }

/// A controlled tab. Group related tabs under a tab-bar semantics container and
/// keep their selected value in the host to preserve it when presenting routes.
class BaterikuTab extends StatelessWidget {
  const BaterikuTab({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.variant = BaterikuTabVariant.shared,
    this.focusNode,
  });

  final String label;
  final bool selected;
  final VoidCallback? onSelected;
  final BaterikuTabVariant variant;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final home = variant == BaterikuTabVariant.home;
    final enabled = onSelected != null;
    return BaterikuControlAction(
      focusNode: focusNode,
      onActivate: onSelected,
      builder: (context, focused) => Semantics(
        role: SemanticsRole.tab,
        label: label,
        selected: selected,
        enabled: enabled,
        onTap: onSelected,
        excludeSemantics: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: BaterikuComponentSizes.fieldBaselineHeight,
            minWidth: BaterikuComponentSizes.fieldBaselineHeight,
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Opacity(
              opacity: !enabled && !home ? 0.45 : 1,
              child: Container(
                constraints: BoxConstraints(
                  minHeight: home
                      ? selected
                            ? BaterikuComponentSizes.homeTabSelectedHeight
                            : BaterikuComponentSizes.homeTabHeight
                      : BaterikuComponentSizes.fieldBaselineHeight,
                ),
                padding: home
                    ? const EdgeInsets.all(
                        BaterikuComponentSizes.homeTabPadding,
                      )
                    : const EdgeInsets.symmetric(
                        horizontal: BaterikuSpace.space16,
                        vertical: BaterikuSpace.space12,
                      ),
                decoration: BoxDecoration(
                  color: selected
                      ? home
                            ? BaterikuLightColors.brandPrimary
                            : BaterikuSemanticColors.surfaceAssistance
                      : BaterikuLightColors.surfaceBase,
                  borderRadius: BorderRadius.circular(
                    home
                        ? BaterikuRadius.radius12
                        : BaterikuComponentSizes.sharedTabRadius,
                  ),
                  border: home && !selected
                      ? Border.all(
                          color: BaterikuNavigationColors.homeTabOutline,
                        )
                      : !home && focused
                      ? Border.all(
                          color: BaterikuSemanticColors.borderFocus,
                          width: BaterikuStroke.stroke2,
                          strokeAlign: BorderSide.strokeAlignInside,
                        )
                      : null,
                ),
                child: Align(
                  widthFactor: home ? null : 1,
                  heightFactor: 1,
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style:
                        (home
                                ? BaterikuTypography.homeServiceTab
                                : BaterikuTypography.labelField)
                            .toTextStyle(
                              color: selected
                                  ? home
                                        ? BaterikuSemanticColors.textPrimary
                                        : BaterikuLightColors.surfaceBase
                                  : BaterikuSemanticColors.textSecondary,
                            ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
