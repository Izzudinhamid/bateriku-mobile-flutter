import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../assets/bateriku_assets.dart';
import '../theme/bateriku_theme.dart';
import '../tokens/bateriku_tokens.dart';
import 'bateriku_button.dart';
import 'bateriku_feedback.dart';

enum BaterikuFeedbackVariant {
  emptyOrders,
  noResults,
  error,
  success,
  loading,
  disabledAction,
}

/// Presents the supplied result. The host decides when to retry or navigate.
class BaterikuFeedbackState extends StatelessWidget {
  const BaterikuFeedbackState({
    super.key,
    required this.variant,
    required this.title,
    required this.message,
    this.symbolAsset,
    this.actionLabel,
    this.onAction,
    this.alternativeLabel,
    this.onAlternative,
    this.statusLabel,
    this.liveRegion = false,
  });

  final BaterikuFeedbackVariant variant;
  final String title;
  final String message;
  final String? symbolAsset;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? alternativeLabel;
  final VoidCallback? onAlternative;
  final String? statusLabel;
  final bool liveRegion;

  @override
  Widget build(BuildContext context) {
    final success = variant == BaterikuFeedbackVariant.success;
    final loading = variant == BaterikuFeedbackVariant.loading;
    final disabled = variant == BaterikuFeedbackVariant.disabledAction;
    final inset = loading || disabled
        ? BaterikuSpace.space16
        : BaterikuSpace.space24;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: BaterikuLightColors.surfaceBase,
        border: Border.all(
          color: BaterikuNavigationColors.navigationDivider,
          width: BaterikuStroke.stroke1,
        ),
        borderRadius: const BorderRadius.all(
          Radius.circular(BaterikuRadius.radius16),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(inset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: BaterikuSpace.space16,
          children: [
            if (loading)
              const ExcludeSemantics(child: _SkeletonProducts())
            else if (success)
              SvgPicture.asset(
                BaterikuAssets.successIllustration,
                height: BaterikuComponentSizes.statusIllustrationMinimum,
                excludeFromSemantics: true,
              )
            else if (symbolAsset case final asset?)
              Center(
                child: Container(
                  width: BaterikuComponentSizes.feedbackSymbol,
                  height: BaterikuComponentSizes.feedbackSymbol,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: variant == BaterikuFeedbackVariant.error
                        ? BaterikuFeedbackColors.errorNoticeFill
                        : BaterikuBookingColors.selectedFill,
                  ),
                  alignment: Alignment.center,
                  child: SvgPicture.asset(asset, excludeFromSemantics: true),
                ),
              ),
            Semantics(
              container: true,
              liveRegion: liveRegion,
              label: [
                title,
                if (disabled && statusLabel != null) statusLabel!,
                message,
              ].join('. '),
              excludeSemantics: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: BaterikuSpace.space8,
                children: [
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: BaterikuTypography.headingCompact.toTextStyle(
                      color: BaterikuSemanticColors.textPrimary,
                    ),
                  ),
                  if (disabled && statusLabel != null)
                    Center(
                      child: BaterikuStatusBadge(
                        kind: BaterikuStatusKind.warning,
                        label: statusLabel!,
                        minimumHeight:
                            BaterikuComponentSizes.compactStatusBadgeHeight,
                      ),
                    ),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: BaterikuTypography.bodyComfortable.toTextStyle(
                      color: BaterikuSemanticColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (actionLabel case final label? when !loading)
              BaterikuButton(
                label: label,
                variant: disabled || success
                    ? ButtonVariant.primary
                    : ButtonVariant.secondary,
                onPressed: disabled ? null : onAction,
              ),
            if (disabled && alternativeLabel != null)
              BaterikuButton(
                label: alternativeLabel!,
                variant: ButtonVariant.secondary,
                onPressed: onAlternative,
              ),
          ],
        ),
      ),
    );
  }
}

class _SkeletonProducts extends StatelessWidget {
  const _SkeletonProducts();

  @override
  Widget build(BuildContext context) => Row(
    spacing: BaterikuSpace.space12,
    children: [
      for (var index = 0; index < 2; index++)
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: BaterikuSpace.space8,
            children: [
              _SkeletonBlock(
                height: BaterikuComponentSizes.feedbackSkeletonMediaHeight,
                radius: BaterikuRadius.radius12,
              ),
              _SkeletonBlock(height: BaterikuTypeSizes.size14),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: _SkeletonBlock(
                  height: BaterikuTypeSizes.size16,
                  width: BaterikuComponentSizes.feedbackSkeletonPriceWidth,
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

class _SkeletonBlock extends StatelessWidget {
  const _SkeletonBlock({
    required this.height,
    this.width = double.infinity,
    this.radius = BaterikuComponentSizes.feedbackSmallRadius,
  });

  final double height;
  final double width;
  final double radius;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: height,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: BaterikuSemanticColors.surfaceSoft,
        borderRadius: BorderRadius.circular(radius),
      ),
    ),
  );
}
