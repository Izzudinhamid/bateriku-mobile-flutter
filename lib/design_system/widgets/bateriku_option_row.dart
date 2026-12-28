import 'package:material_ui/material_ui.dart';

import '../theme/bateriku_theme.dart';
import '../tokens/bateriku_tokens.dart';

/// A Bateriku radio row. Place related rows in Flutter's [RadioGroup] to share
/// selection, focus traversal and arrow-key navigation.
class BaterikuOptionRow<T extends Object> extends StatefulWidget {
  const BaterikuOptionRow({
    super.key,
    required this.value,
    required this.title,
    this.detail,
    this.meta,
    this.enabled = true,
    this.selectedLabel = 'Selected',
    this.unselectedLabel = 'Not selected',
    this.disabledLabel = 'Unavailable',
    this.focusNode,
    this.toggleable = false,
  });

  final T value;
  final String title;
  final String? detail;
  final String? meta;
  final bool enabled;
  final String selectedLabel;
  final String unselectedLabel;
  final String disabledLabel;
  final FocusNode? focusNode;
  final bool toggleable;

  @override
  State<BaterikuOptionRow<T>> createState() => _BaterikuOptionRowState<T>();
}

class _BaterikuOptionRowState<T extends Object>
    extends State<BaterikuOptionRow<T>> {
  final _internalFocus = FocusNode();

  @override
  void dispose() {
    _internalFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final group = RadioGroup.maybeOf<T>(context);
    assert(
      group != null,
      'BaterikuOptionRow requires a RadioGroup of the same value type.',
    );
    final selected = group?.groupValue == widget.value;
    final enabled = widget.enabled && group != null;
    final stateText = selected ? widget.selectedLabel : widget.unselectedLabel;
    return MergeSemantics(
      child: Semantics(
        enabled: enabled,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: BaterikuSpace.space4,
          children: [
            RawRadio<T>(
              value: widget.value,
              mouseCursor: WidgetStateMouseCursor.clickable,
              toggleable: widget.toggleable,
              focusNode: widget.focusNode ?? _internalFocus,
              autofocus: false,
              groupRegistry: group,
              enabled: enabled,
              builder: (context, state) => Opacity(
                opacity: enabled ? 1 : 0.5,
                child: _row(
                  context,
                  selected: selected,
                  focused:
                      enabled && state.states.contains(WidgetState.focused),
                ),
              ),
            ),
            ExcludeSemantics(
              child: Text(
                enabled ? stateText : '$stateText · ${widget.disabledLabel}',
                style: BaterikuTypography.extended12RegularAuto.toTextStyle(
                  color: BaterikuSemanticColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(
    BuildContext context, {
    required bool selected,
    required bool focused,
  }) {
    final focusColor =
        Theme.of(context).extension<BaterikuThemeColors>()?.focusBorder ??
        BaterikuSemanticColors.borderFocus;
    final borderWidth = selected
        ? BaterikuStroke.stroke2
        : BaterikuStroke.stroke1;
    return Container(
      foregroundDecoration: focused
          ? BoxDecoration(
              borderRadius: const BorderRadius.all(
                Radius.circular(BaterikuRadius.radius12),
              ),
              border: Border.all(
                color: focusColor,
                width: BaterikuStroke.stroke2,
                strokeAlign: BorderSide.strokeAlignOutside,
              ),
            )
          : null,
      padding: const EdgeInsets.all(BaterikuSpace.space16),
      decoration: BoxDecoration(
        color: selected
            ? BaterikuFormColors.selectedOptionSurface
            : BaterikuLightColors.surfaceBase,
        borderRadius: const BorderRadius.all(
          Radius.circular(BaterikuRadius.radius12),
        ),
        border: Border.all(
          color: selected
              ? BaterikuFormColors.selectedOptionBorder
              : BaterikuFormColors.unselectedOptionBorder,
          width: borderWidth,
        ),
      ),
      child: Row(
        spacing: BaterikuSpace.space12,
        children: [
          Container(
            width: BaterikuComponentSizes.fieldIconExtent,
            height: BaterikuComponentSizes.fieldIconExtent,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: selected
                    ? BaterikuFormColors.selectedOptionBorder
                    : BaterikuFormColors.unselectedOptionIndicator,
                width: BaterikuStroke.stroke2,
              ),
            ),
            child: selected
                ? const SizedBox.square(
                    dimension: BaterikuComponentSizes.optionIndicatorDotExtent,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: BaterikuFormColors.selectedOptionBorder,
                      ),
                    ),
                  )
                : null,
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: BaterikuComponentSizes.optionDetailGap,
              children: [
                Text(
                  widget.title,
                  style: BaterikuTypography.labelField.toTextStyle(
                    color: BaterikuSemanticColors.textPrimary,
                  ),
                ),
                if (widget.detail case final detail?)
                  Text(
                    detail,
                    style: BaterikuTypography.extended12RegularAuto.toTextStyle(
                      color: BaterikuSemanticColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          if (widget.meta case final meta?)
            Flexible(
              child: Text(
                meta,
                style: BaterikuTypography.labelField.toTextStyle(
                  color: BaterikuSemanticColors.textPrimary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
