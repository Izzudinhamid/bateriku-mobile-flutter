import 'dart:math' as math;

import 'package:bateriku_ui/design_system/theme/bateriku_theme.dart';
import 'package:bateriku_ui/design_system/tokens/bateriku_tokens.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final theme = BaterikuTheme.verifiedLight;
  final defaults = ThemeData(useMaterial3: true, brightness: Brightness.light);

  test('maps verified Light roles and retains unmapped Material defaults', () {
    expect(
      theme.colorScheme,
      defaults.colorScheme.copyWith(
        primary: BaterikuLightColors.brandPrimary,
        onPrimary: BaterikuLightColors.textOnBrand,
        surface: BaterikuLightColors.surfaceBase,
        onSurface: BaterikuSemanticColors.textPrimary,
        onSurfaceVariant: BaterikuSemanticColors.textSecondary,
        outline: BaterikuSemanticColors.borderControl,
        error: BaterikuLightColors.statusErrorText,
        errorContainer: BaterikuLightColors.statusErrorSurface,
        onErrorContainer: BaterikuLightColors.statusErrorText,
      ),
    );
    expect(theme.brightness, Brightness.light);
    expect(theme.canvasColor, BaterikuSemanticColors.surfaceCanvas);
    expect(theme.scaffoldBackgroundColor, BaterikuSemanticColors.surfaceCanvas);
    expect(theme.dividerColor, defaults.dividerColor);
    expect(theme.focusColor, defaults.focusColor);
    expect(theme.materialTapTargetSize, defaults.materialTapTargetSize);
    expect(theme.visualDensity, defaults.visualDensity);
  });

  test('exposes the approved focus, surface, text, and status colors', () {
    final colors = theme.extension<BaterikuThemeColors>()!;
    expect(colors.focusBorder, BaterikuSemanticColors.borderFocus);
    expect(colors.softSurface, BaterikuSemanticColors.surfaceSoft);
    expect(colors.assistanceSurface, BaterikuSemanticColors.surfaceAssistance);
    expect(colors.mutedText, BaterikuLightColors.textMuted);
    expect(colors.onPressedText, BaterikuSemanticColors.textOnPressed);
    expect(colors.success, (
      surface: BaterikuLightColors.statusSuccessSurface,
      text: BaterikuLightColors.statusSuccessText,
    ));
    expect(colors.warning, (
      surface: BaterikuLightColors.statusWarningSurface,
      text: BaterikuLightColors.statusWarningText,
    ));
    expect(colors.error, (
      surface: BaterikuLightColors.statusErrorSurface,
      text: BaterikuLightColors.statusErrorText,
    ));
    expect(colors.info, (
      surface: BaterikuLightColors.statusInfoSurface,
      text: BaterikuLightColors.statusInfoText,
    ));
  });

  test(
    'retains unmapped colors when copying or interpolating the extension',
    () {
      final colors = theme.extension<BaterikuThemeColors>()!;
      final changed = colors.copyWith(
        focusBorder: BaterikuSemanticColors.borderControl,
        info: colors.success,
      );
      expect(changed.focusBorder, BaterikuSemanticColors.borderControl);
      expect(changed.info, colors.success);
      expect(changed.warning, colors.warning);
      expect(colors.lerp(null, 0.5), same(colors));

      final halfway = colors.lerp(changed, 0.5);
      expect(
        halfway.focusBorder,
        Color.lerp(colors.focusBorder, changed.focusBorder, 0.5),
      );
      expect(
        halfway.info.text,
        Color.lerp(colors.info.text, changed.info.text, 0.5),
      );
      expect(halfway.warning, colors.warning);
    },
  );

  test('mapped normal-text color pairs pass the contrast preflight', () {
    final scheme = theme.colorScheme;
    final colors = theme.extension<BaterikuThemeColors>()!;
    final pairs = <String, BaterikuStatusColors>{
      'brand action': (surface: scheme.primary, text: scheme.onPrimary),
      'base surface': (surface: scheme.surface, text: scheme.onSurface),
      'secondary text on base': (
        surface: scheme.surface,
        text: scheme.onSurfaceVariant,
      ),
      'canvas': (
        surface: theme.scaffoldBackgroundColor,
        text: scheme.onSurface,
      ),
      'success': colors.success,
      'warning': colors.warning,
      'error': colors.error,
      'info': colors.info,
    };
    for (final pair in pairs.entries) {
      final surface = pair.value.surface.computeLuminance();
      final text = pair.value.text.computeLuminance();
      final ratio =
          (math.max(surface, text) + 0.05) / (math.min(surface, text) + 0.05);
      expect(ratio, greaterThanOrEqualTo(4.5), reason: pair.key);
    }
  });

  test('maps the named text slots on both base and brand surfaces', () {
    List<TextStyle?> mapped(TextTheme text) => [
      text.displayLarge,
      text.headlineLarge,
      text.headlineMedium,
      text.headlineSmall,
      text.titleLarge,
      text.titleMedium,
      text.bodyLarge,
      text.bodyMedium,
      text.bodySmall,
      text.labelLarge,
      text.labelMedium,
      text.labelSmall,
    ];
    const styles = [
      BaterikuTypography.displayLarge,
      BaterikuTypography.headingLarge,
      BaterikuTypography.headingScreen,
      BaterikuTypography.headingSection,
      BaterikuTypography.headingCompact,
      BaterikuTypography.headingSmall,
      BaterikuTypography.bodyComfortable,
      BaterikuTypography.bodyDefault,
      BaterikuTypography.captionDefault,
      BaterikuTypography.labelAction,
      BaterikuTypography.labelField,
      BaterikuTypography.labelSmall,
    ];
    expect(
      mapped(theme.textTheme),
      styles.map(
        (style) => style.toTextStyle(color: theme.colorScheme.onSurface),
      ),
    );
    expect(
      mapped(theme.primaryTextTheme),
      styles.map(
        (style) => style.toTextStyle(color: theme.colorScheme.onPrimary),
      ),
    );
    expect(
      theme.textTheme.displayMedium!.fontSize,
      defaults.textTheme.displayMedium!.fontSize,
    );
    expect(
      theme.textTheme.titleSmall!.fontSize,
      defaults.textTheme.titleSmall!.fontSize,
    );
  });

  test(
    'converts verified Inter typography without changing source metrics',
    () {
      final action = theme.textTheme.labelLarge!;
      expect(action.fontFamily, 'Inter');
      expect(action.fontFamilyFallback, isNull);
      expect(action.fontWeight, FontWeight.w600);
      expect(action.fontSize, 16);
      expect(action.height, 20 / 16);
      expect(action.letterSpacing, 0);
      expect(
        theme.textTheme.bodyMedium!.height,
        BaterikuTypography.bodyDefault.lineHeight.value! / 100,
      );

      final input = BaterikuTypography.bodyInput.toTextStyle();
      expect(input.height, kTextHeightNone);
      expect(theme.textTheme.bodyMedium!.merge(input).height, kTextHeightNone);
    },
  );

  test(
    'converts pixel and percent metrics without normalizing their units',
    () {
      // Synthetic metrics exercise conversion without adding a design token.
      const fixture = BaterikuTextStyleToken(
        fontFamily: 'Test fixture',
        fontSize: 20,
        fontWeight: FontWeight.w500,
        fontStyle: FontStyle.italic,
        lineHeight: BaterikuTextMetric.pixels(24),
        letterSpacing: BaterikuTextMetric.percent(5),
        decoration: TextDecoration.lineThrough,
      );
      final style = fixture.toTextStyle();
      expect(style.height, 1.2);
      expect(style.letterSpacing, 1);
      expect(style.fontStyle, FontStyle.italic);
      expect(style.decoration, TextDecoration.lineThrough);
    },
  );

  testWidgets(
    'themed text respects inherited scaling and keeps its semantics',
    (tester) async {
      const label = 'Appointment details and service location';
      const labelKey = Key('theme-test-label');
      const width =
          260.0; // A layout fixture, not a supported-device threshold.
      Future<RenderParagraph> pumpText(TextScaler scaler) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            themeMode: ThemeMode.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: scaler),
              child: child!,
            ),
            home: Builder(
              builder: (context) {
                final inherited = Theme.of(context);
                expect(
                  inherited.extension<BaterikuThemeColors>()!.focusBorder,
                  BaterikuSemanticColors.borderFocus,
                );
                expect(
                  MediaQuery.textScalerOf(context).scale(16),
                  scaler.scale(16),
                );
                return Center(
                  child: SizedBox(
                    width: width,
                    child: Text(
                      label,
                      key: labelKey,
                      style: inherited.textTheme.bodyMedium,
                    ),
                  ),
                );
              },
            ),
          ),
        );
        return tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.byKey(labelKey),
            matching: find.byType(RichText),
          ),
        );
      }

      final semantics = tester.ensureSemantics();
      try {
        final defaultHeight = (await pumpText(TextScaler.noScaling))
            .size
            .height;
        final enlarged = await pumpText(TextScaler.linear(2));
        expect(enlarged.textScaler.scale(14), 28);
        expect(enlarged.size.height, greaterThan(defaultHeight));
        expect(enlarged.size.width, lessThanOrEqualTo(width));
        expect(tester.getSemantics(find.byKey(labelKey)).label, label);
        expect(tester.takeException(), isNull);
      } finally {
        semantics.dispose();
      }
    },
  );
}
