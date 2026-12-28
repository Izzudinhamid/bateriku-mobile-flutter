import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../assets/bateriku_assets.dart';
import '../theme/bateriku_theme.dart';
import '../tokens/bateriku_tokens.dart';

class BaterikuStepIndicator extends StatelessWidget {
  const BaterikuStepIndicator({
    super.key,
    required this.currentStep,
    this.stepCount = 5,
    this.label,
    this.liveRegion = false,
  }) : assert(stepCount > 0),
       assert(currentStep > 0 && currentStep <= stepCount);

  final int currentStep;
  final int stepCount;
  final String? label;
  final bool liveRegion;

  @override
  Widget build(BuildContext context) {
    final announcement = label ?? 'Step $currentStep of $stepCount';
    return Semantics(
      container: true,
      liveRegion: liveRegion,
      label: announcement,
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: BaterikuComponentSizes.stepIndicatorGap,
        children: [
          Text(
            announcement,
            style: BaterikuTypography.captionEmphasis.toTextStyle(
              color: BaterikuSemanticColors.textSecondary,
            ),
          ),
          Row(
            spacing: BaterikuComponentSizes.stepIndicatorGap,
            children: [
              for (var step = 1; step <= stepCount; step++)
                Expanded(
                  child: Container(
                    height: BaterikuPrimitiveDimensions.size4,
                    decoration: BoxDecoration(
                      color: step <= currentStep
                          ? BaterikuLightColors.brandPrimary
                          : BaterikuFormColors.unselectedOptionBorder,
                      borderRadius: const BorderRadius.all(
                        Radius.circular(
                          BaterikuComponentSizes.stepSegmentRadius,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

enum BaterikuTimelineStatus {
  done('Done'),
  current('Current'),
  upcoming('Upcoming'),
  issue('Issue');

  const BaterikuTimelineStatus(this.label);

  final String label;
}

/// Renders a single host-supplied event. Event ordering belongs to the caller.
class BaterikuTimelineStep extends StatelessWidget {
  const BaterikuTimelineStep({
    super.key,
    required this.status,
    required this.title,
    this.detail,
    this.statusLabel,
    this.showConnector = true,
  });

  final BaterikuTimelineStatus status;
  final String title;
  final String? detail;
  final String? statusLabel;
  final bool showConnector;

  @override
  Widget build(BuildContext context) {
    final (dot, labelColor) = switch (status) {
      BaterikuTimelineStatus.done => (
        BaterikuLightColors.brandPrimary,
        BaterikuSemanticColors.textPrimary,
      ),
      BaterikuTimelineStatus.current => (
        BaterikuLightColors.surfaceBase,
        BaterikuSemanticColors.textPrimary,
      ),
      BaterikuTimelineStatus.upcoming => (
        BaterikuFormColors.unselectedOptionBorder,
        BaterikuSemanticColors.textSecondary,
      ),
      BaterikuTimelineStatus.issue => (
        BaterikuLightColors.statusErrorText,
        BaterikuLightColors.statusErrorText,
      ),
    };
    final supportingText = [statusLabel ?? status.label, ?detail].join(' · ');
    return Semantics(
      container: true,
      label: '$title. $supportingText',
      excludeSemantics: true,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: BaterikuSpace.space12,
          children: [
            Column(
              spacing: BaterikuSpace.space4,
              children: [
                Container(
                  width: BaterikuSpace.space16,
                  height: BaterikuSpace.space16,
                  decoration: BoxDecoration(
                    color: dot,
                    shape: BoxShape.circle,
                    border: status == BaterikuTimelineStatus.current
                        ? Border.all(
                            color: BaterikuSemanticColors.borderFocus,
                            width: BaterikuComponentSizes.timelineCurrentStroke,
                          )
                        : null,
                  ),
                ),
                if (showConnector)
                  Expanded(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight:
                            BaterikuComponentSizes.timelineConnectorHeight,
                      ),
                      child: ColoredBox(
                        color: status == BaterikuTimelineStatus.done
                            ? BaterikuLightColors.brandPrimary
                            : BaterikuFormColors.unselectedOptionBorder,
                        child: const SizedBox(width: BaterikuStroke.stroke2),
                      ),
                    ),
                  ),
              ],
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: BaterikuSpace.space12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: BaterikuSpace.space4,
                  children: [
                    Text(
                      title,
                      style: BaterikuTypography.labelField.toTextStyle(
                        color: labelColor,
                      ),
                    ),
                    Text(
                      supportingText,
                      style: BaterikuTypography.captionDefault.toTextStyle(
                        color: BaterikuSemanticColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Four milestones from the verified master. The host supplies the current
/// index from ordered status data and can localize the progress summary.
class BaterikuServiceProgress extends StatelessWidget {
  const BaterikuServiceProgress({
    super.key,
    required this.milestones,
    required this.currentIndex,
    this.semanticLabel,
    this.liveRegion = false,
  }) : assert(currentIndex >= 0 && currentIndex < 4);

  final List<String> milestones;
  final int currentIndex;
  final String? semanticLabel;
  final bool liveRegion;

  @override
  Widget build(BuildContext context) {
    assert(milestones.length == 4);
    return Semantics(
      container: true,
      liveRegion: liveRegion,
      label:
          semanticLabel ??
          'Current status: ${milestones[currentIndex]}. '
              'Step ${currentIndex + 1} of ${milestones.length}',
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (index, label) in milestones.indexed)
            Expanded(
              child: Column(
                spacing: BaterikuSpace.space8,
                children: [
                  _ServiceMarker(
                    leading: index > 0,
                    trailing: index < milestones.length - 1,
                    done: index < currentIndex,
                    current: index == currentIndex,
                  ),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style:
                        (index == currentIndex
                                ? BaterikuTypography.extended10Bold145pct
                                : BaterikuTypography.extended10Regular145pct)
                            .toTextStyle(
                              color: index <= currentIndex
                                  ? BaterikuSemanticColors.textPrimary
                                  : BaterikuSemanticColors.textSecondary,
                            ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ServiceMarker extends StatelessWidget {
  const _ServiceMarker({
    required this.leading,
    required this.trailing,
    required this.done,
    required this.current,
  });

  final bool leading;
  final bool trailing;
  final bool done;
  final bool current;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: _track(leading, done || current)),
      Container(
        width: BaterikuComponentSizes.interfaceIconSize,
        height: BaterikuComponentSizes.interfaceIconSize,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: done || current
              ? BaterikuLightColors.brandPrimary
              : BaterikuSemanticColors.surfaceSoft,
        ),
        child: done
            ? SvgPicture.asset(
                BaterikuAssets.progressCheckMark,
                excludeFromSemantics: true,
              )
            : SizedBox.square(
                dimension: BaterikuSpace.space6,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: current
                        ? BaterikuPrimitiveColors.hex181c1d
                        : BaterikuSemanticColors.textSecondary,
                  ),
                ),
              ),
      ),
      Expanded(child: _track(trailing, done)),
    ],
  );

  Widget _track(bool visible, bool completed) => SizedBox(
    height: BaterikuStroke.stroke2,
    child: ColoredBox(
      color: !visible
          ? BaterikuLightColors.surfaceBase
          : completed
          ? BaterikuLightColors.brandPrimary
          : BaterikuNavigationColors.navigationDivider,
    ),
  );
}
