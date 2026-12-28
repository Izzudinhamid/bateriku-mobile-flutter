import 'package:material_ui/material_ui.dart';

import '../theme/bateriku_theme.dart';
import '../tokens/bateriku_tokens.dart';

/// Common persistent label, outline and message for the shared form fields.
class BaterikuFieldFrame extends StatelessWidget {
  const BaterikuFieldFrame({
    super.key,
    required this.label,
    required this.control,
    this.belowControl,
    this.helperText,
    this.errorText,
    this.focused = false,
    this.readOnly = false,
    this.enabled = true,
  });

  final String label;
  final Widget control;
  final Widget? belowControl;
  final String? helperText;
  final String? errorText;
  final bool focused;
  final bool readOnly;
  final bool enabled;

  static OutlineInputBorder outline({
    bool focused = false,
    bool error = false,
  }) => OutlineInputBorder(
    borderRadius: const BorderRadius.all(
      Radius.circular(BaterikuRadius.radius12),
    ),
    borderSide: BorderSide(
      color: error
          ? BaterikuLightColors.statusErrorText
          : focused
          ? BaterikuSemanticColors.surfaceAssistance
          : BaterikuSemanticColors.borderControl,
      width: focused || error ? BaterikuStroke.stroke2 : BaterikuStroke.stroke1,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final message = errorText ?? helperText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: BaterikuSpace.space8,
      children: [
        ExcludeSemantics(
          child: Text(
            label,
            style: BaterikuTypography.labelField.toTextStyle(
              color: focused
                  ? BaterikuSemanticColors.surfaceAssistance
                  : BaterikuSemanticColors.textPrimary,
            ),
          ),
        ),
        control,
        ?belowControl,
        if (message != null)
          Semantics(
            liveRegion: errorText != null && enabled,
            label: errorText == null ? message : '$label: $message',
            excludeSemantics: true,
            child: Text(
              message,
              style: BaterikuTypography.bodyComfortable.toTextStyle(
                color: errorText != null
                    ? BaterikuLightColors.statusErrorText
                    : readOnly
                    ? BaterikuSemanticColors.textPrimary
                    : BaterikuSemanticColors.textSecondary,
              ),
            ),
          ),
      ],
    );
  }
}
