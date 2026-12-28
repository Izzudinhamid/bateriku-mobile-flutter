import 'dart:ui';

enum BaterikuTextUnit { pixels, percent, auto }

class BaterikuTextMetric {
  const BaterikuTextMetric.pixels(double size)
    : this._(BaterikuTextUnit.pixels, size);

  const BaterikuTextMetric.percent(double percentage)
    : this._(BaterikuTextUnit.percent, percentage);

  const BaterikuTextMetric.auto() : this._(BaterikuTextUnit.auto, null);

  const BaterikuTextMetric._(this.unit, this.value);

  final BaterikuTextUnit unit;
  final double? value;
}

/// A verified Figma text style. Font registration belongs to the Flutter theme.
class BaterikuTextStyleToken {
  const BaterikuTextStyleToken({
    required this.fontFamily,
    required this.fontSize,
    required this.fontWeight,
    required this.fontStyle,
    required this.lineHeight,
    required this.letterSpacing,
    required this.decoration,
  });

  final String fontFamily;
  final double fontSize;
  final FontWeight fontWeight;
  final FontStyle fontStyle;
  final BaterikuTextMetric lineHeight;
  final BaterikuTextMetric letterSpacing;
  final TextDecoration decoration;
}
