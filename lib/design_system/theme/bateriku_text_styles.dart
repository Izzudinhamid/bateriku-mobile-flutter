import 'package:material_ui/material_ui.dart';

import '../tokens/bateriku_tokens.dart';

/// Converts a Figma typography token to a Flutter style before text scaling.
extension BaterikuTextStyleConversion on BaterikuTextStyleToken {
  TextStyle toTextStyle({Color? color}) => TextStyle(
    color: color,
    fontFamily: fontFamily,
    fontSize: fontSize,
    fontWeight: fontWeight,
    fontStyle: fontStyle,
    height: switch (lineHeight.unit) {
      BaterikuTextUnit.pixels => lineHeight.value! / fontSize,
      BaterikuTextUnit.percent => lineHeight.value! / 100,
      BaterikuTextUnit.auto => kTextHeightNone,
    },
    letterSpacing: switch (letterSpacing.unit) {
      BaterikuTextUnit.pixels => letterSpacing.value,
      BaterikuTextUnit.percent => fontSize * letterSpacing.value! / 100,
      BaterikuTextUnit.auto => null,
    },
    decoration: decoration,
  );
}

TextTheme mapBaterikuTextTheme(TextTheme defaults, {required Color color}) {
  TextStyle style(BaterikuTextStyleToken token) =>
      token.toTextStyle(color: color);

  return defaults.copyWith(
    displayLarge: style(BaterikuTypography.displayLarge),
    headlineLarge: style(BaterikuTypography.headingLarge),
    headlineMedium: style(BaterikuTypography.headingScreen),
    headlineSmall: style(BaterikuTypography.headingSection),
    titleLarge: style(BaterikuTypography.headingCompact),
    titleMedium: style(BaterikuTypography.headingSmall),
    bodyLarge: style(BaterikuTypography.bodyComfortable),
    bodyMedium: style(BaterikuTypography.bodyDefault),
    bodySmall: style(BaterikuTypography.captionDefault),
    labelLarge: style(BaterikuTypography.labelAction),
    labelMedium: style(BaterikuTypography.labelField),
    labelSmall: style(BaterikuTypography.labelSmall),
  );
}
