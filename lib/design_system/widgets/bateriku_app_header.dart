import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../assets/bateriku_assets.dart';
import '../theme/bateriku_theme.dart';
import '../tokens/bateriku_tokens.dart';
import 'bateriku_control_action.dart';

enum BaterikuHeaderLayout { title, sideTitle, empty, location }

enum BaterikuHeaderActionKind {
  back('Back', BaterikuAssets.headerBackIcon),
  close('Close', BaterikuAssets.closeIcon),
  cart('Cart', BaterikuAssets.headerCartIcon),
  notification('Notifications', BaterikuAssets.headerNotificationIcon),
  alert('Unread notifications', BaterikuAssets.headerNotificationIcon);

  const BaterikuHeaderActionKind(this.defaultLabel, this.asset);

  final String defaultLabel;
  final String asset;
}

/// A 48 px header control. The host defines what Back, Close, and other actions do.
class BaterikuHeaderAction extends StatelessWidget {
  const BaterikuHeaderAction({
    super.key,
    required this.kind,
    required this.onPressed,
    this.label,
    this.focusNode,
    this.iconColor,
  });

  final BaterikuHeaderActionKind kind;
  final VoidCallback? onPressed;
  final String? label;
  final FocusNode? focusNode;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final alert = kind == BaterikuHeaderActionKind.alert;
    final icon = SvgPicture.asset(
      kind.asset,
      colorFilter: iconColor == null
          ? null
          : ColorFilter.mode(iconColor!, BlendMode.srcIn),
      excludeFromSemantics: true,
    );
    return SizedBox.square(
      dimension: BaterikuComponentSizes.fieldBaselineHeight,
      child: Tooltip(
        message: label ?? kind.defaultLabel,
        excludeFromSemantics: true,
        child: TextButton(
          focusNode: focusNode,
          onPressed: onPressed,
          style: ButtonStyle(
            padding: const WidgetStatePropertyAll(EdgeInsets.zero),
            minimumSize: const WidgetStatePropertyAll(
              Size.square(BaterikuComponentSizes.fieldBaselineHeight),
            ),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.standard,
            overlayColor: const WidgetStatePropertyAll(Colors.transparent),
            splashFactory: NoSplash.splashFactory,
            animationDuration: Duration.zero,
            shape: const WidgetStatePropertyAll(
              RoundedRectangleBorder(
                borderRadius: BorderRadius.all(
                  Radius.circular(BaterikuRadius.radius12),
                ),
              ),
            ),
            backgroundColor: WidgetStateProperty.resolveWith(
              (states) => !alert && states.contains(WidgetState.pressed)
                  ? BaterikuSemanticColors.surfaceSoft
                  : Colors.transparent,
            ),
            side: WidgetStateProperty.resolveWith(
              (states) =>
                  !alert &&
                      states.contains(WidgetState.focused) &&
                      !states.contains(WidgetState.pressed) &&
                      !states.contains(WidgetState.disabled)
                  ? const BorderSide(
                      color: BaterikuSemanticColors.borderFocus,
                      width: BaterikuStroke.stroke2,
                    )
                  : BorderSide.none,
            ),
          ),
          child: Semantics(
            label: label ?? kind.defaultLabel,
            child: Opacity(
              opacity: onPressed == null && !alert ? 0.45 : 1,
              child: alert
                  ? Stack(
                      children: [
                        icon,
                        const Positioned(
                          right: 0,
                          top: 0,
                          child: SizedBox.square(
                            dimension:
                                BaterikuComponentSizes.headerUnreadDotExtent,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: BaterikuLightColors.brandPrimary,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  : icon,
            ),
          ),
        ),
      ),
    );
  }
}

/// A header layout matching the shared Figma masters. All actions are optional
/// and remain owned by the parent, including the location picker.
class BaterikuAppHeader extends StatelessWidget {
  const BaterikuAppHeader({
    super.key,
    this.layout = BaterikuHeaderLayout.title,
    this.title = '',
    this.leading,
    this.trailing,
    this.locationLabel = 'Your location',
    this.onLocationPressed,
  });

  final BaterikuHeaderLayout layout;
  final String title;
  final BaterikuHeaderAction? leading;
  final BaterikuHeaderAction? trailing;
  final String locationLabel;
  final VoidCallback? onLocationPressed;

  static const _emptyAction = SizedBox.square(
    dimension: BaterikuComponentSizes.fieldBaselineHeight,
  );

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: BaterikuLightColors.surfaceBase,
    child: SafeArea(
      bottom: false,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: BaterikuComponentSizes.appHeaderHeight,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: BaterikuSpace.space16,
          ),
          child: Row(
            spacing: BaterikuSpace.space8,
            children: [
              leading ?? _emptyAction,
              Expanded(child: _title()),
              trailing ?? _emptyAction,
            ],
          ),
        ),
      ),
    ),
  );

  Widget _title() => switch (layout) {
    BaterikuHeaderLayout.empty => const SizedBox.shrink(),
    BaterikuHeaderLayout.location => _location(),
    BaterikuHeaderLayout.title || BaterikuHeaderLayout.sideTitle => Semantics(
      header: true,
      child: Text(
        title,
        textAlign: layout == BaterikuHeaderLayout.title
            ? TextAlign.center
            : TextAlign.start,
        style: BaterikuTypography.labelField.toTextStyle(
          color: BaterikuSemanticColors.surfaceAssistance,
        ),
      ),
    ),
  };

  Widget _location() => BaterikuControlAction(
    onActivate: onLocationPressed,
    builder: (context, _) => Semantics(
      label: '$locationLabel, $title',
      button: onLocationPressed != null,
      onTap: onLocationPressed,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: BaterikuComponentSizes.fieldBaselineHeight,
        ),
        child: Row(
          spacing: BaterikuComponentSizes.locationHorizontalGap,
          children: [
            SvgPicture.asset(
              BaterikuAssets.headerLocationIcon,
              excludeFromSemantics: true,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: BaterikuComponentSizes.locationVerticalGap,
                children: [
                  Text(
                    locationLabel,
                    style: BaterikuTypography.extended10SemiBold145pct
                        .toTextStyle(
                          color: BaterikuSemanticColors.textSecondary,
                        ),
                  ),
                  Row(
                    spacing: BaterikuComponentSizes.locationChevronGap,
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          style: BaterikuTypography.headerLocationValue
                              .toTextStyle(
                                color: BaterikuSemanticColors.textPrimary,
                              ),
                        ),
                      ),
                      SvgPicture.asset(
                        BaterikuAssets.headerLocationChevronIcon,
                        excludeFromSemantics: true,
                      ),
                    ],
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
