import 'dart:math' as math;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/state/screen_data.dart';
import '../../design_system/assets/bateriku_assets.dart';
import '../../design_system/theme/bateriku_theme.dart';
import '../../design_system/tokens/bateriku_tokens.dart';
import '../../design_system/widgets/bateriku_button.dart';
import '../../design_system/widgets/bateriku_dropdown_field.dart';
import '../../design_system/widgets/bateriku_feedback.dart';
import '../../design_system/widgets/bateriku_stacked_footer.dart';
import '../onboarding/screens/onboarding_sign_in_gate.dart';
import 'state/garage_controller.dart';

String garageDate(DateTime? date) {
  if (date == null) return 'Not set';
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${date.day.toString().padLeft(2, '0')} ${months[date.month - 1]} ${date.year}';
}

String garageMileage(int? value) {
  if (value == null) return 'Not added';
  final digits = value.toString();
  final result = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) result.write(',');
    result.write(digits[i]);
  }
  return '$result km';
}

List<BaterikuDropdownOption<String>> garageOptions(Iterable<String> values) => [
  for (final value in values)
    BaterikuDropdownOption(value: value, label: value),
];

class GarageHeading extends StatelessWidget {
  const GarageHeading(this.text, {super.key, this.large = false});
  final String text;
  final bool large;
  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style:
          (large
                  ? BaterikuTypography.headingScreen
                  : BaterikuTypography.headingCompact)
              .toTextStyle(color: BaterikuSemanticColors.textPrimary),
    ),
  );
}

class GarageSupportingText extends StatelessWidget {
  const GarageSupportingText(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: BaterikuTypography.bodyDefault.toTextStyle(
      color: BaterikuSemanticColors.textSecondary,
    ),
  );
}

class GaragePanel extends StatelessWidget {
  const GaragePanel({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: BaterikuLightColors.surfaceBase,
      borderRadius: BorderRadius.circular(BaterikuRadius.radius16),
      border: Border.all(color: BaterikuNavigationColors.navigationDivider),
    ),
    child: Padding(
      padding: const EdgeInsets.all(BaterikuSpace.space16),
      child: child,
    ),
  );
}

/// Current Garage forms use the shared header and footer. Fixed actions are
/// retained when space permits, with one scrolling surface in short viewports.
class GaragePage extends StatelessWidget {
  const GaragePage({
    super.key,
    required this.title,
    required this.children,
    this.onBack,
    this.primary,
    this.secondary,
    this.actionMessage,
    this.canPop = true,
  });
  final String title;
  final List<Widget> children;
  final VoidCallback? onBack;
  final BaterikuFooterAction? primary, secondary;
  final Widget? actionMessage;
  final bool canPop;

  @override
  Widget build(BuildContext context) {
    final footer = primary == null
        ? null
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (actionMessage != null)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: BaterikuComponentSizes.footerHorizontalInset,
                  ),
                  child: actionMessage!,
                ),
              BaterikuStackedFooter(
                primary: primary!,
                secondary: secondary,
                topPadding: actionMessage == null
                    ? BaterikuSpace.space12
                    : BaterikuSpace.space16,
              ),
            ],
          );
    return PopScope(
      canPop: canPop,
      child: Scaffold(
        backgroundColor: BaterikuSemanticColors.surfaceCanvas,
        body: SafeArea(
          bottom: primary == null,
          child: Column(
            children: [
              ColoredBox(
                color: BaterikuLightColors.surfaceBase,
                child: OnboardingProtectedHeader(
                  title: title,
                  onBack: () {
                    if (canPop) {
                      (onBack ?? () => Navigator.of(context).maybePop())();
                    }
                  },
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final actionHeight = math.max(
                      BaterikuComponentSizes.buttonBaselineHeight,
                      MediaQuery.textScalerOf(context).scale(
                            BaterikuTypography.labelAction.lineHeight.value!,
                          ) +
                          BaterikuSpace.space32,
                    );
                    final footerHeight = footer == null
                        ? 0.0
                        : actionHeight * (secondary == null ? 1 : 2) +
                              BaterikuSpace.space12 +
                              BaterikuSpace.space16 +
                              (secondary == null ? 0 : BaterikuSpace.space16) +
                              MediaQuery.paddingOf(context).bottom;
                    final content = Padding(
                      padding: const EdgeInsets.fromLTRB(
                        BaterikuSpace.space16,
                        BaterikuSpace.space16,
                        BaterikuSpace.space16,
                        BaterikuSpace.space12,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: BaterikuSpace.space12,
                        children: children,
                      ),
                    );
                    if (footer == null ||
                        constraints.maxHeight >
                            footerHeight +
                                BaterikuComponentSizes.fieldBaselineHeight) {
                      return Column(
                        children: [
                          Expanded(
                            child: SingleChildScrollView(
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              child: content,
                            ),
                          ),
                          if (footer != null)
                            if (actionMessage == null)
                              footer
                            else
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxHeight:
                                      constraints.maxHeight -
                                      BaterikuComponentSizes
                                          .fieldBaselineHeight,
                                ),
                                child: SingleChildScrollView(
                                  reverse: true,
                                  child: footer,
                                ),
                              ),
                        ],
                      );
                    }
                    return SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      child: Column(children: [content, footer]),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class GarageReadMessage extends StatelessWidget {
  const GarageReadMessage({
    super.key,
    required this.phase,
    required this.onRetry,
    required this.subject,
    this.retained = false,
  });
  final ReadPhase phase;
  final VoidCallback onRetry;
  final String subject;
  final bool retained;

  @override
  Widget build(BuildContext context) {
    final busy =
        phase == ReadPhase.initial ||
        phase == ReadPhase.loading ||
        phase == ReadPhase.refreshing;
    final offline = phase == ReadPhase.offline;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: BaterikuSpace.space8,
      children: [
        BaterikuNotice(
          kind: busy || retained
              ? BaterikuNoticeKind.neutral
              : BaterikuNoticeKind.error,
          title: busy
              ? 'Loading $subject…'
              : offline
              ? 'You’re offline'
              : 'Couldn’t load $subject',
          message: busy
              ? 'Please wait.'
              : retained
              ? 'Showing previously loaded information. Refresh before making changes.'
              : 'Check your connection and try again.',
          liveRegion: true,
        ),
        if (!busy)
          BaterikuButton(
            label: 'Try again',
            variant: ButtonVariant.secondary,
            onPressed: onRetry,
          ),
      ],
    );
  }
}

class GarageVehicleName extends StatelessWidget {
  const GarageVehicleName(this.vehicle, {super.key});
  final GarageVehicle vehicle;
  @override
  Widget build(BuildContext context) =>
      Text(vehicle.title, style: BaterikuTypography.labelField.toTextStyle());
}

class GaragePhoto extends StatelessWidget {
  const GaragePhoto({super.key, required this.vehicle, this.hero = false});
  final GarageVehicle vehicle;
  final bool hero;
  @override
  Widget build(BuildContext context) {
    final asset = hero ? vehicle.hero ?? vehicle.photo : vehicle.photo;
    if (asset == null) {
      // Older Home fixtures have verified identity but no approved vehicle
      // photography. Use the existing car glyph in the compact summary.
      return Center(
        child: SvgPicture.asset(
          BaterikuAssets.carIcon,
          width: 24,
          height: 24,
          excludeFromSemantics: true,
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(BaterikuRadius.radius8),
      child: Image.asset(
        asset,
        fit: BoxFit.contain,
        excludeFromSemantics: true,
      ),
    );
  }
}
