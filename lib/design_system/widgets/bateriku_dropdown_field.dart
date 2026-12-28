import 'dart:math' as math;
import 'dart:ui' show SemanticsValidationResult;

import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../assets/bateriku_assets.dart';
import '../theme/bateriku_theme.dart';
import '../tokens/bateriku_tokens.dart';
import 'bateriku_control_action.dart';
import 'bateriku_field_frame.dart';
import 'bateriku_selection_mark.dart';

/// A caller-supplied dropdown choice. Values must be unique within a field.
class BaterikuDropdownOption<T extends Object> {
  const BaterikuDropdownOption({required this.value, required this.label});

  final T value;
  final String label;
}

/// Controlled picker with a floating menu anchored to the input outline.
class BaterikuDropdownField<T extends Object> extends StatefulWidget {
  const BaterikuDropdownField({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
    this.placeholder,
    this.helperText,
    this.errorText,
    this.focusNode,
  });

  final String label;
  final List<BaterikuDropdownOption<T>> options;
  final T? value;
  final ValueChanged<T>? onChanged;
  final String? placeholder;
  final String? helperText;
  final String? errorText;
  final FocusNode? focusNode;

  @override
  State<BaterikuDropdownField<T>> createState() =>
      _BaterikuDropdownFieldState<T>();
}

class _BaterikuDropdownFieldState<T extends Object>
    extends State<BaterikuDropdownField<T>> {
  final _internalTrigger = FocusNode();
  final _optionScope = FocusScopeNode();
  final _menu = MenuController();

  FocusNode get _trigger => widget.focusNode ?? _internalTrigger;
  bool get _enabled => widget.onChanged != null && widget.options.isNotEmpty;
  bool get _expanded => _enabled && _menu.isOpen;

  @override
  void didUpdateWidget(BaterikuDropdownField<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_enabled && _menu.isOpen) _menu.close();
  }

  @override
  void dispose() {
    _internalTrigger.dispose();
    _optionScope.dispose();
    super.dispose();
  }

  void _open({bool focusFirst = false}) {
    if (!_enabled) return;
    if (!_menu.isOpen) _menu.open();
    if (focusFirst) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _expanded) _optionScope.nextFocus();
      });
    }
  }

  void _close({required bool restoreFocus}) {
    if (!_menu.isOpen) return;
    if (restoreFocus && _enabled) _trigger.requestFocus();
    _menu.close();
  }

  void _menuClosed() {
    if (!mounted) return;
    if (_optionScope.hasFocus && _enabled) _trigger.requestFocus();
    setState(() {});
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || !_enabled) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape && _expanded) {
      _close(restoreFocus: true);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.arrowUp) {
      if (_trigger.hasPrimaryFocus) {
        _open(focusFirst: true);
      } else if (_optionScope.hasFocus) {
        if (key == LogicalKeyboardKey.arrowDown) {
          _optionScope.focusInDirection(TraversalDirection.down);
        } else {
          _optionScope.focusInDirection(TraversalDirection.up);
        }
      } else {
        return KeyEventResult.ignored;
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final chosen = widget.options
        .where((option) => option.value == widget.value)
        .firstOrNull;
    return PopScope<Object?>(
      canPop: !_expanded,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close(restoreFocus: true);
      },
      child: Focus(
        canRequestFocus: false,
        onFocusChange: (within) {
          if (!within && !_optionScope.hasFocus) _close(restoreFocus: false);
        },
        child: ListenableBuilder(
          listenable: _trigger,
          builder: (context, _) => _field(context, chosen, _trigger.hasFocus),
        ),
      ),
    );
  }

  Widget _field(
    BuildContext context,
    BaterikuDropdownOption<T>? chosen,
    bool focused,
  ) {
    final hasFocus = focused || _expanded;
    final error = _enabled && widget.errorText != null;
    final colors = Theme.of(context).extension<BaterikuThemeColors>();
    final border = BaterikuFieldFrame.outline(focused: hasFocus, error: error);
    final display = chosen?.label ?? widget.placeholder ?? '';
    return BaterikuFieldFrame(
      label: widget.label,
      helperText: widget.helperText,
      errorText: widget.errorText,
      enabled: _enabled,
      focused: hasFocus,
      control: RawMenuAnchor(
        controller: _menu,
        childFocusNode: _trigger,
        useRootOverlay: true,
        consumeOutsideTaps: true,
        onOpen: () => setState(() {}),
        onClose: _menuClosed,
        overlayBuilder: _floatingMenu,
        child: Focus(
          canRequestFocus: false,
          onKeyEvent: _handleKey,
          child: BaterikuControlAction(
            focusNode: _trigger,
            onActivate: _enabled ? _activateTrigger : null,
            builder: (context, _) => Semantics(
              label: widget.label,
              value: display,
              button: true,
              enabled: _enabled,
              expanded: _expanded,
              validationResult: error
                  ? SemanticsValidationResult.invalid
                  : SemanticsValidationResult.none,
              onTap: _enabled ? _activateTrigger : null,
              child: ExcludeSemantics(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: BaterikuComponentSizes.fieldBaselineHeight,
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: _enabled
                          ? BaterikuLightColors.surfaceBase
                          : colors?.softSurface ??
                                BaterikuSemanticColors.surfaceSoft,
                      borderRadius: border.borderRadius,
                      border: Border.fromBorderSide(border.borderSide),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: BaterikuSpace.space16,
                      ),
                      child: Row(
                        spacing: BaterikuSpace.space12,
                        children: [
                          Expanded(
                            child: Text(
                              display,
                              style: BaterikuTypography.bodyInput.toTextStyle(
                                color: !_enabled
                                    ? BaterikuSemanticColors.textSecondary
                                    : chosen != null
                                    ? BaterikuSemanticColors.surfaceAssistance
                                    : hasFocus || error
                                    ? BaterikuSemanticColors.textPrimary
                                    : BaterikuSemanticColors.textSecondary,
                              ),
                            ),
                          ),
                          RotatedBox(
                            quarterTurns: _expanded ? 2 : 0,
                            child: SvgPicture.asset(
                              BaterikuAssets.chevronDownIcon,
                              width: BaterikuComponentSizes.fieldIconExtent,
                              height: BaterikuComponentSizes.fieldIconExtent,
                              colorFilter: ColorFilter.mode(
                                _enabled
                                    ? BaterikuSemanticColors.textSecondary
                                    : BaterikuLightColors.textMuted,
                                BlendMode.srcIn,
                              ),
                              excludeFromSemantics: true,
                            ),
                          ),
                        ],
                      ),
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

  void _activateTrigger() {
    _trigger.requestFocus();
    if (_expanded) {
      _close(restoreFocus: true);
    } else {
      _open();
    }
  }

  Widget _floatingMenu(BuildContext context, RawMenuOverlayInfo info) {
    // The root overlay includes the native safe area and keyboard. SafeArea
    // and resizing Scaffolds can remove those insets from the field context.
    final media = MediaQuery.of(Overlay.of(context, rootOverlay: true).context);
    final safeArea = media.padding.deflateRect(
      media.viewInsets.deflateRect(Offset.zero & info.overlaySize),
    );
    return CustomSingleChildLayout(
      delegate: _DropdownMenuLayout(
        anchor: info.anchorRect,
        safeArea: safeArea,
      ),
      child: TapRegion(
        groupId: info.tapRegionGroupId,
        consumeOutsideTaps: true,
        onTapOutside: (_) => _close(restoreFocus: false),
        child: Focus(
          canRequestFocus: false,
          onKeyEvent: _handleKey,
          child: FocusScope(
            node: _optionScope,
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              label: '${widget.label} options',
              child: _options(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _options() => Container(
    padding: const EdgeInsets.all(BaterikuSpace.space4),
    decoration: BoxDecoration(
      color: BaterikuLightColors.surfaceBase,
      borderRadius: const BorderRadius.all(
        Radius.circular(BaterikuRadius.radius8),
      ),
      border: Border.all(color: BaterikuFormColors.dropdownMenuBorder),
    ),
    child: SingleChildScrollView(
      primary: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final option in widget.options)
            _option(option, selected: option.value == widget.value),
        ],
      ),
    ),
  );

  Widget _option(BaterikuDropdownOption<T> option, {required bool selected}) {
    void select() {
      if (!_expanded ||
          !widget.options.any((item) => item.value == option.value)) {
        return;
      }
      final onChanged = widget.onChanged;
      _close(restoreFocus: true);
      onChanged?.call(option.value);
    }

    return BaterikuControlAction(
      key: ValueKey(option.value),
      onActivate: select,
      onFocusChange: (focused) {
        if (focused) {
          final context = _optionScope.focusedChild?.context;
          final target = context?.findRenderObject();
          if (context != null && target != null) {
            // Scroll only the floating list, never the underlying form.
            Scrollable.maybeOf(context)?.position.ensureVisible(target);
          }
        }
      },
      builder: (context, focused) => Semantics(
        button: true,
        selected: selected,
        onTap: select,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: BaterikuComponentSizes.fieldBaselineHeight,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: BaterikuSpace.space12,
          ),
          decoration: BoxDecoration(
            color: selected ? BaterikuFormColors.dropdownSelectedSurface : null,
            borderRadius: const BorderRadius.all(
              Radius.circular(BaterikuComponentSizes.dropdownOptionRadius),
            ),
            border: focused
                ? Border.all(
                    color: BaterikuSemanticColors.borderFocus,
                    width: BaterikuStroke.stroke2,
                    strokeAlign: BorderSide.strokeAlignInside,
                  )
                : null,
          ),
          child: Row(
            spacing: BaterikuSpace.space12,
            children: [
              Expanded(
                child: Text(
                  option.label,
                  style: BaterikuTypography.bodyInput.toTextStyle(
                    color: BaterikuSemanticColors.textPrimary,
                  ),
                ),
              ),
              if (selected)
                const BaterikuSelectionMark(
                  color: BaterikuPrimitiveColors.hex181c1d,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lay the menu out at its natural height up to the space available on the
/// larger side of the anchor. Prefer below when the measured menu fits there.
class _DropdownMenuLayout extends SingleChildLayoutDelegate {
  const _DropdownMenuLayout({required this.anchor, required this.safeArea});

  final Rect anchor, safeArea;

  double get _belowTop => (anchor.bottom + BaterikuSpace.space8).clamp(
    safeArea.top,
    safeArea.bottom,
  );
  double get _aboveBottom =>
      (anchor.top - BaterikuSpace.space8).clamp(safeArea.top, safeArea.bottom);
  double get _below => safeArea.bottom - _belowTop;
  double get _above => _aboveBottom - safeArea.top;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final width = math.min(anchor.width, math.max(0.0, safeArea.width));
    return BoxConstraints(
      minWidth: width,
      maxWidth: width,
      maxHeight: math.max(_above, _below),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) => Offset(
    anchor.left.clamp(safeArea.left, safeArea.right - childSize.width),
    childSize.height <= _below ? _belowTop : _aboveBottom - childSize.height,
  );

  @override
  bool shouldRelayout(_DropdownMenuLayout oldDelegate) =>
      anchor != oldDelegate.anchor || safeArea != oldDelegate.safeArea;
}
