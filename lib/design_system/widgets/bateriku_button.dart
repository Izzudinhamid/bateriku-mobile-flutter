import 'package:material_ui/material_ui.dart';

import '../theme/bateriku_theme.dart';
import '../tokens/bateriku_tokens.dart';

enum ButtonVariant { primary, secondary, ghost, tertiary }

/// The shared Bateriku action button. The caller owns validation and submission.
class BaterikuButton extends StatelessWidget {
  const BaterikuButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = ButtonVariant.primary,
    this.isLoading = false,
    this.loadingLabel = defaultLoadingLabel,
    this.loadingAnnouncement,
    this.focusNode,
    this.statesController,
    this.alignArrowToEnd = false,
    this.labelColor,
    this.showArrow = true,
  });

  static const defaultLoadingLabel = 'Loading…';

  final String label;
  final ButtonVariant variant;

  /// A null action disables the button. Loading also suppresses this action.
  final VoidCallback? onPressed;
  final bool isLoading;

  /// The visible busy label. Callers can localize it or name the pending action.
  final String loadingLabel;

  /// Optional localized announcement. The default includes the action name.
  final String? loadingAnnouncement;
  final FocusNode? focusNode;

  /// Allows an arrow-bearing action to use the full available content width.
  /// Ghost buttons keep their existing centered group by default.
  final bool alignArrowToEnd;

  /// Optional, explicitly approved semantic color for the enabled label.
  /// Disabled actions retain the shared muted text role.
  final Color? labelColor;

  /// Leave the existing variant arrow enabled unless the action explicitly
  /// calls for a text-only treatment.
  final bool showArrow;

  /// Allows observers and development fixtures to inspect visual interaction states.
  final WidgetStatesController? statesController;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<BaterikuThemeColors>();
    final softSurface =
        colors?.softSurface ?? BaterikuSemanticColors.surfaceSoft;
    final focusBorder =
        colors?.focusBorder ?? BaterikuSemanticColors.borderFocus;
    final outlined =
        variant == ButtonVariant.secondary || variant == ButtonVariant.tertiary;
    final hasArrow =
        showArrow &&
        !isLoading &&
        onPressed != null &&
        (variant == ButtonVariant.ghost || variant == ButtonVariant.tertiary);

    Color background(Set<WidgetState> states) {
      final disabled = !isLoading && states.contains(WidgetState.disabled);
      final pressed = !isLoading && states.contains(WidgetState.pressed);
      return switch (variant) {
        ButtonVariant.primary when disabled =>
          BaterikuLightButtonColors.primaryDisabled,
        ButtonVariant.primary when pressed =>
          BaterikuLightButtonColors.primaryPressed,
        ButtonVariant.primary => BaterikuLightColors.brandPrimary,
        _ when disabled || pressed => softSurface,
        ButtonVariant.ghost => Colors.transparent,
        _ => BaterikuLightColors.surfaceBase,
      };
    }

    final text = Text(
      isLoading ? loadingLabel : label,
      textAlign: TextAlign.center,
    );
    final Widget content = hasArrow
        ? Row(
            mainAxisSize: MainAxisSize.min,
            spacing: BaterikuSpace.space8,
            children: [
              Flexible(
                // Fill the space before the trailing arrow when requested.
                child: variant == ButtonVariant.tertiary || alignArrowToEnd
                    ? Align(heightFactor: 1, child: text)
                    : text,
              ),
              ExcludeSemantics(
                child: Text(
                  '→',
                  style: BaterikuTypography.labelAction.toTextStyle(
                    color: BaterikuLightColors.textOnBrand,
                  ),
                ),
              ),
            ],
          )
        : text;

    return TextButton(
      onPressed: isLoading ? null : onPressed,
      focusNode: focusNode,
      statesController: statesController,
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(
          Size(0, BaterikuComponentSizes.buttonBaselineHeight),
        ),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(
            horizontal: BaterikuSpace.space24,
            vertical: BaterikuSpace.space16,
          ),
        ),
        shape: const WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.all(
              Radius.circular(BaterikuRadius.radius12),
            ),
          ),
        ),
        side: WidgetStateProperty.resolveWith((states) {
          if (!isLoading &&
              !states.contains(WidgetState.disabled) &&
              !states.contains(WidgetState.pressed) &&
              states.contains(WidgetState.focused)) {
            return BorderSide(
              color: focusBorder,
              width: BaterikuStroke.stroke2,
            );
          }
          return outlined
              ? const BorderSide(
                  color: BaterikuSemanticColors.borderControl,
                  width: BaterikuStroke.stroke1,
                )
              : BorderSide.none;
        }),
        backgroundColor: WidgetStateProperty.resolveWith(background),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => !isLoading && states.contains(WidgetState.disabled)
              ? BaterikuSemanticColors.textSecondary
              : labelColor ?? BaterikuSemanticColors.textPrimary,
        ),
        textStyle: WidgetStateProperty.resolveWith((states) {
          final actionStyle = BaterikuTypography.labelAction.toTextStyle();
          return variant == ButtonVariant.ghost &&
                  !isLoading &&
                  states.contains(WidgetState.pressed)
              ? actionStyle.copyWith(fontWeight: FontWeight.w400)
              : actionStyle;
        }),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        splashFactory: NoSplash.splashFactory,
        animationDuration: Duration.zero,
        visualDensity: VisualDensity.standard,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: isLoading
          ? Semantics(
              liveRegion: true,
              label: loadingAnnouncement ?? '$label, $loadingLabel',
              excludeSemantics: true,
              child: content,
            )
          : content,
    );
  }
}
