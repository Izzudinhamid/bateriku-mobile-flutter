import 'package:material_ui/material_ui.dart';

import '../theme/bateriku_theme.dart';
import '../tokens/bateriku_tokens.dart';
import 'bateriku_control_action.dart';
import 'bateriku_selection_mark.dart';

// The Figma masters use this opacity on checkbox and checked switch marks.
const _inactiveMarkOpacity = 0.45;

/// A controlled Boolean checkbox with a visible label and state.
class BaterikuCheckbox extends StatelessWidget {
  const BaterikuCheckbox({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.checkedLabel = 'Checked',
    this.uncheckedLabel = 'Unchecked',
    this.disabledLabel = 'Unavailable',
    this.focusNode,
  });

  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final String checkedLabel;
  final String uncheckedLabel;
  final String disabledLabel;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) => _ToggleControl(
    label: label,
    stateLabel: value ? checkedLabel : uncheckedLabel,
    disabledLabel: disabledLabel,
    value: value,
    onChanged: onChanged,
    focusNode: focusNode,
    extent: BaterikuComponentSizes.checkboxReferenceExtent,
    indicator: Opacity(
      opacity: onChanged == null ? _inactiveMarkOpacity : 1,
      child: value
          ? const BaterikuSelectionMark()
          : Container(
              width: BaterikuComponentSizes.fieldIconExtent,
              height: BaterikuComponentSizes.fieldIconExtent,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: BaterikuPrimitiveColors.hex181c1d),
              ),
            ),
    ),
  );
}

/// A controlled on/off Switch using the Bateriku track and thumb dimensions.
class BaterikuSwitch extends StatelessWidget {
  const BaterikuSwitch({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.onLabel = 'On',
    this.offLabel = 'Off',
    this.disabledLabel = 'Unavailable',
    this.focusNode,
  });

  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final String onLabel;
  final String offLabel;
  final String disabledLabel;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) => _ToggleControl(
    label: label,
    stateLabel: value ? onLabel : offLabel,
    disabledLabel: disabledLabel,
    value: value,
    onChanged: onChanged,
    focusNode: focusNode,
    isSwitch: true,
    extent: BaterikuComponentSizes.switchReferenceExtent,
    indicator: Opacity(
      opacity: onChanged == null && value ? _inactiveMarkOpacity : 1,
      child: Container(
        width: BaterikuComponentSizes.switchReferenceExtent,
        height: BaterikuComponentSizes.switchTrackHeight,
        padding: const EdgeInsets.all(BaterikuComponentSizes.switchTrackInset),
        alignment: value
            ? AlignmentDirectional.centerEnd
            : AlignmentDirectional.centerStart,
        decoration: BoxDecoration(
          color: value
              ? BaterikuLightColors.brandPrimary
              : onChanged == null
              ? BaterikuFormColors.dropdownMenuBorder
              : BaterikuFormColors.unselectedOptionBorder,
          borderRadius: const BorderRadius.all(
            Radius.circular(BaterikuComponentSizes.switchTrackRadius),
          ),
        ),
        child: SizedBox.square(
          dimension: BaterikuComponentSizes.interfaceIconSize,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: value
                  ? BaterikuLightColors.surfaceBase
                  : BaterikuSemanticColors.surfaceAssistance,
            ),
          ),
        ),
      ),
    ),
  );
}

class _ToggleControl extends StatelessWidget {
  const _ToggleControl({
    required this.label,
    required this.stateLabel,
    required this.disabledLabel,
    required this.value,
    required this.onChanged,
    required this.extent,
    required this.indicator,
    this.focusNode,
    this.isSwitch = false,
  });

  final String label;
  final String stateLabel;
  final String disabledLabel;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final FocusNode? focusNode;
  final double extent;
  final Widget indicator;
  final bool isSwitch;

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    void toggle() => onChanged?.call(!value);
    return BaterikuControlAction(
      focusNode: focusNode,
      onActivate: enabled ? toggle : null,
      builder: (context, focused) => Semantics(
        label: label,
        enabled: enabled,
        checked: isSwitch ? null : value,
        toggled: isSwitch ? value : null,
        onTap: enabled ? toggle : null,
        child: ExcludeSemantics(
          child: Row(
            spacing: BaterikuSpace.space8,
            children: [
              SizedBox.square(
                dimension: extent,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.all(
                      Radius.circular(BaterikuRadius.radius8),
                    ),
                    border: focused
                        ? Border.all(
                            color:
                                Theme.of(context)
                                    .extension<BaterikuThemeColors>()
                                    ?.focusBorder ??
                                BaterikuSemanticColors.borderFocus,
                            width: BaterikuStroke.stroke2,
                            strokeAlign: BorderSide.strokeAlignInside,
                          )
                        : null,
                  ),
                  child: Center(child: indicator),
                ),
              ),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: BaterikuTypography.labelField.toTextStyle(
                        color: BaterikuSemanticColors.textPrimary,
                      ),
                    ),
                    Text(
                      enabled ? stateLabel : '$stateLabel · $disabledLabel',
                      style: BaterikuTypography.extended12RegularAuto
                          .toTextStyle(
                            color: BaterikuSemanticColors.textSecondary,
                          ),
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
}
