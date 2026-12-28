import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../assets/bateriku_assets.dart';
import '../theme/bateriku_theme.dart';
import '../tokens/bateriku_tokens.dart';
import 'bateriku_control_action.dart';

class BaterikuShortcutRow extends StatelessWidget {
  const BaterikuShortcutRow({
    super.key,
    required this.title,
    required this.detail,
    required this.onPressed,
    this.icon = BaterikuAssets.rewardsIcon,
  });

  final String title;
  final String detail;
  final VoidCallback? onPressed;
  final String icon;

  @override
  Widget build(BuildContext context) => _NavigationRow(
    title: title,
    detail: detail,
    onPressed: onPressed,
    icon: icon,
    shortcut: true,
  );
}

class BaterikuSettingsRow extends StatelessWidget {
  const BaterikuSettingsRow({
    super.key,
    required this.title,
    required this.detail,
    required this.onPressed,
    this.icon = BaterikuAssets.settingsVehicleIcon,
  });

  final String title;
  final String detail;
  final VoidCallback? onPressed;
  final String icon;

  @override
  Widget build(BuildContext context) => _NavigationRow(
    title: title,
    detail: detail,
    onPressed: onPressed,
    icon: icon,
    shortcut: false,
  );
}

class _NavigationRow extends StatelessWidget {
  const _NavigationRow({
    required this.title,
    required this.detail,
    required this.onPressed,
    required this.icon,
    required this.shortcut,
  });

  final String title;
  final String detail;
  final VoidCallback? onPressed;
  final String icon;
  final bool shortcut;

  @override
  Widget build(BuildContext context) => BaterikuControlAction(
    onActivate: onPressed,
    builder: (context, _) => Semantics(
      label: '$title, $detail',
      button: true,
      enabled: onPressed != null,
      onTap: onPressed,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: shortcut
              ? BaterikuComponentSizes.navigationShortcutHeight
              : BaterikuComponentSizes.navigationSettingsHeight,
        ),
        child: DecoratedBox(
          decoration: shortcut
              ? BoxDecoration(
                  color: BaterikuLightColors.surfaceBase,
                  borderRadius: const BorderRadius.all(
                    Radius.circular(BaterikuRadius.radius16),
                  ),
                  border: Border.all(
                    color: BaterikuNavigationColors.navigationDivider,
                  ),
                )
              : const BoxDecoration(),
          child: Padding(
            padding: shortcut
                ? const EdgeInsets.all(
                    BaterikuSpace.space12 + BaterikuStroke.stroke1,
                  )
                : EdgeInsets.zero,
            child: Row(
              spacing: shortcut
                  ? BaterikuComponentSizes.navigationShortcutGap
                  : BaterikuSpace.space12,
              children: [
                SizedBox.square(
                  dimension: BaterikuComponentSizes.navigationRowIconExtent,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: shortcut
                          ? BaterikuNavigationColors.navigationSelectedSurface
                          : BaterikuSemanticColors.surfaceCanvas,
                      borderRadius: const BorderRadius.all(
                        Radius.circular(BaterikuRadius.radius12),
                      ),
                    ),
                    child: Center(
                      child: SvgPicture.asset(icon, excludeFromSemantics: true),
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    spacing: BaterikuComponentSizes.optionDetailGap,
                    children: [
                      Text(
                        title,
                        style:
                            (shortcut
                                    ? BaterikuTypography.labelField
                                    : BaterikuTypography.extended14Medium145pct)
                                .toTextStyle(
                                  color: BaterikuSemanticColors.textPrimary,
                                ),
                      ),
                      Text(
                        detail,
                        style: BaterikuTypography.captionDefault.toTextStyle(
                          color: BaterikuSemanticColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (shortcut)
                  Text(
                    '›',
                    style: BaterikuTypography.headingSection.toTextStyle(
                      color: BaterikuSemanticColors.borderFocus,
                    ),
                  )
                else
                  SvgPicture.asset(
                    BaterikuAssets.settingsChevronIcon,
                    excludeFromSemantics: true,
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
