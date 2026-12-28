import 'dart:math' as math;
import 'dart:ui' show SemanticsValidationResult;

import 'package:material_ui/material_ui.dart';

import '../theme/bateriku_theme.dart';
import '../tokens/bateriku_tokens.dart';
import 'bateriku_field_frame.dart';

/// Persistent-label input. The caller owns validation and can retain the value
/// and focus across recoverable errors using a controller and a focus node.
class BaterikuTextField extends StatefulWidget {
  const BaterikuTextField({
    super.key,
    required this.label,
    this.controller,
    this.focusNode,
    this.placeholder,
    this.helperText,
    this.errorText,
    this.enabled = true,
    this.readOnly = false,
    this.keyboardType,
    this.textInputAction,
    this.onChanged,
    this.onSubmitted,
    this.autofillHints,
    this.leading,
  });

  final String label;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? placeholder;
  final String? helperText;
  final String? errorText;
  final bool enabled;
  final bool readOnly;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final Iterable<String>? autofillHints;

  /// Optional content-sized control inside the outline before the editable value.
  final Widget? leading;

  @override
  State<BaterikuTextField> createState() => _BaterikuTextFieldState();
}

class _BaterikuTextFieldState extends State<BaterikuTextField> {
  final _internalFocus = FocusNode();

  @override
  void dispose() {
    _internalFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final focus = widget.focusNode ?? _internalFocus;
    return ListenableBuilder(
      listenable: focus,
      builder: (context, _) {
        final focused = widget.enabled && focus.hasFocus;
        final error = widget.enabled && widget.errorText != null;
        final colors = Theme.of(context).extension<BaterikuThemeColors>();
        final controlBorder = BaterikuFieldFrame.outline(error: error);
        final inputStyle = BaterikuTypography.bodyInput.toTextStyle(
          color: widget.enabled
              ? BaterikuSemanticColors.surfaceAssistance
              : BaterikuSemanticColors.textSecondary,
        );
        final inputMetrics = TextPainter(
          text: TextSpan(style: inputStyle),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        );
        // InputDecorator paints around the content and padding. Derive the
        // padding from the scaled line so the visible outline fills the target.
        final verticalPadding = math.max(
          0.0,
          (BaterikuComponentSizes.fieldBaselineHeight -
                  inputMetrics.preferredLineHeight) /
              2,
        );
        inputMetrics.dispose();
        return BaterikuFieldFrame(
          label: widget.label,
          helperText: widget.helperText,
          errorText: widget.errorText,
          enabled: widget.enabled,
          readOnly: widget.readOnly,
          focused: focused,
          control: Semantics(
            label: widget.label,
            validationResult: error
                ? SemanticsValidationResult.invalid
                : SemanticsValidationResult.none,
            child: TextSelectionTheme(
              data: const TextSelectionThemeData(
                selectionColor: BaterikuLightColors.statusInfoSurface,
                selectionHandleColor: BaterikuSemanticColors.surfaceAssistance,
              ),
              child: TextField(
                controller: widget.controller,
                focusNode: focus,
                enabled: widget.enabled,
                readOnly: widget.readOnly,
                keyboardType: widget.keyboardType,
                textInputAction: widget.textInputAction,
                autofillHints: widget.autofillHints,
                onChanged: widget.onChanged,
                onSubmitted: widget.onSubmitted,
                cursorColor: BaterikuSemanticColors.surfaceAssistance,
                cursorErrorColor: BaterikuLightColors.statusErrorText,
                style: inputStyle,
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: widget.enabled && !widget.readOnly
                      ? BaterikuLightColors.surfaceBase
                      : colors?.softSurface ??
                            BaterikuSemanticColors.surfaceSoft,
                  constraints: const BoxConstraints(
                    minHeight: BaterikuComponentSizes.fieldBaselineHeight,
                  ),
                  prefixIcon: widget.leading,
                  prefixIconConstraints: widget.leading == null
                      ? null
                      : const BoxConstraints(
                          minHeight: BaterikuComponentSizes.fieldBaselineHeight,
                        ),
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: BaterikuSpace.space16,
                    vertical: verticalPadding,
                  ),
                  hintText: widget.placeholder,
                  hintStyle: BaterikuTypography.bodyInput.toTextStyle(
                    color: focused || error
                        ? BaterikuSemanticColors.textPrimary
                        : BaterikuSemanticColors.textSecondary,
                  ),
                  border: controlBorder,
                  enabledBorder: controlBorder,
                  focusedBorder: BaterikuFieldFrame.outline(
                    focused: true,
                    error: error,
                  ),
                  disabledBorder: BaterikuFieldFrame.outline(),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
