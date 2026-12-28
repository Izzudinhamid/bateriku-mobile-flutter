import 'package:material_ui/material_ui.dart';

import '../tokens/bateriku_tokens.dart';
import 'bateriku_text_styles.dart';
import 'bateriku_theme_colors.dart';

export 'bateriku_text_styles.dart' show BaterikuTextStyleConversion;
export 'bateriku_theme_colors.dart';

/// Shared Flutter theme entry point for the Bateriku Design System.
abstract final class BaterikuTheme {
  /// Opt-in theme using the verified Figma Light palette.
  ///
  /// Product approval of the pilot mode is tracked separately.
  static final ThemeData verifiedLight = _buildVerifiedLight();

  static ThemeData _buildVerifiedLight() {
    final defaults = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
    );
    const colors = BaterikuThemeColors(
      focusBorder: BaterikuSemanticColors.borderFocus,
      softSurface: BaterikuSemanticColors.surfaceSoft,
      assistanceSurface: BaterikuSemanticColors.surfaceAssistance,
      mutedText: BaterikuLightColors.textMuted,
      onPressedText: BaterikuSemanticColors.textOnPressed,
      success: (
        surface: BaterikuLightColors.statusSuccessSurface,
        text: BaterikuLightColors.statusSuccessText,
      ),
      warning: (
        surface: BaterikuLightColors.statusWarningSurface,
        text: BaterikuLightColors.statusWarningText,
      ),
      error: (
        surface: BaterikuLightColors.statusErrorSurface,
        text: BaterikuLightColors.statusErrorText,
      ),
      info: (
        surface: BaterikuLightColors.statusInfoSurface,
        text: BaterikuLightColors.statusInfoText,
      ),
    );
    final scheme = defaults.colorScheme.copyWith(
      primary: BaterikuLightColors.brandPrimary,
      onPrimary: BaterikuLightColors.textOnBrand,
      surface: BaterikuLightColors.surfaceBase,
      onSurface: BaterikuSemanticColors.textPrimary,
      onSurfaceVariant: BaterikuSemanticColors.textSecondary,
      outline: BaterikuSemanticColors.borderControl,
      error: colors.error.text,
      errorContainer: colors.error.surface,
      onErrorContainer: colors.error.text,
    );
    final theme = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      canvasColor: BaterikuSemanticColors.surfaceCanvas,
      scaffoldBackgroundColor: BaterikuSemanticColors.surfaceCanvas,
      dividerColor: defaults.dividerColor,
      extensions: const [colors],
    );
    return theme.copyWith(
      textTheme: mapBaterikuTextTheme(theme.textTheme, color: scheme.onSurface),
      primaryTextTheme: mapBaterikuTextTheme(
        theme.primaryTextTheme,
        color: scheme.onPrimary,
      ),
    );
  }
}
