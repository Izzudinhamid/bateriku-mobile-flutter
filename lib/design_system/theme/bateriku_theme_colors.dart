import 'package:material_ui/material_ui.dart';

typedef BaterikuStatusColors = ({Color surface, Color text});

/// Figma color roles that need explicit names beyond Flutter's ColorScheme.
class BaterikuThemeColors extends ThemeExtension<BaterikuThemeColors> {
  const BaterikuThemeColors({
    required this.focusBorder,
    required this.softSurface,
    required this.assistanceSurface,
    required this.mutedText,
    required this.onPressedText,
    required this.success,
    required this.warning,
    required this.error,
    required this.info,
  });

  final Color focusBorder;
  final Color softSurface;
  final Color assistanceSurface;
  final Color mutedText;
  final Color onPressedText;
  final BaterikuStatusColors success;
  final BaterikuStatusColors warning;
  final BaterikuStatusColors error;
  final BaterikuStatusColors info;

  @override
  BaterikuThemeColors copyWith({
    Color? focusBorder,
    Color? softSurface,
    Color? assistanceSurface,
    Color? mutedText,
    Color? onPressedText,
    BaterikuStatusColors? success,
    BaterikuStatusColors? warning,
    BaterikuStatusColors? error,
    BaterikuStatusColors? info,
  }) => BaterikuThemeColors(
    focusBorder: focusBorder ?? this.focusBorder,
    softSurface: softSurface ?? this.softSurface,
    assistanceSurface: assistanceSurface ?? this.assistanceSurface,
    mutedText: mutedText ?? this.mutedText,
    onPressedText: onPressedText ?? this.onPressedText,
    success: success ?? this.success,
    warning: warning ?? this.warning,
    error: error ?? this.error,
    info: info ?? this.info,
  );

  @override
  BaterikuThemeColors lerp(covariant BaterikuThemeColors? other, double t) {
    if (other == null || identical(this, other)) return this;

    Color color(Color start, Color end) => Color.lerp(start, end, t)!;

    BaterikuStatusColors status(
      BaterikuStatusColors start,
      BaterikuStatusColors end,
    ) => (
      surface: color(start.surface, end.surface),
      text: color(start.text, end.text),
    );

    return BaterikuThemeColors(
      focusBorder: color(focusBorder, other.focusBorder),
      softSurface: color(softSurface, other.softSurface),
      assistanceSurface: color(assistanceSurface, other.assistanceSurface),
      mutedText: color(mutedText, other.mutedText),
      onPressedText: color(onPressedText, other.onPressedText),
      success: status(success, other.success),
      warning: status(warning, other.warning),
      error: status(error, other.error),
      info: status(info, other.info),
    );
  }
}
