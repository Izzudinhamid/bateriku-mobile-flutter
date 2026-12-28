import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../assets/bateriku_assets.dart';
import '../theme/bateriku_theme.dart';
import '../tokens/bateriku_tokens.dart';
import 'bateriku_control_action.dart';

enum BaterikuStatusKind { success, warning, error, info }

enum BaterikuNoticeKind { info, warning, error, success, neutral }

enum BaterikuBannerTone { negative, informative, positive }

class BaterikuStatusBadge extends StatelessWidget {
  const BaterikuStatusBadge({
    super.key,
    required this.kind,
    required this.label,
    this.minimumHeight = BaterikuComponentSizes.statusBadgeHeight,
    this.liveRegion = false,
  });

  final BaterikuStatusKind kind;
  final String label;
  final double minimumHeight;
  final bool liveRegion;

  @override
  Widget build(BuildContext context) {
    final (fill, text) = switch (kind) {
      BaterikuStatusKind.success => (
        BaterikuLightColors.statusSuccessSurface,
        BaterikuLightColors.statusSuccessText,
      ),
      BaterikuStatusKind.warning => (
        BaterikuLightColors.statusWarningSurface,
        BaterikuLightColors.statusWarningText,
      ),
      BaterikuStatusKind.error => (
        BaterikuLightColors.statusErrorSurface,
        BaterikuLightColors.statusErrorText,
      ),
      BaterikuStatusKind.info => (
        BaterikuLightColors.statusInfoSurface,
        BaterikuLightColors.statusInfoText,
      ),
    };
    return Semantics(
      liveRegion: liveRegion,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          borderRadius: const BorderRadius.all(
            Radius.circular(BaterikuRadius.radius999),
          ),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: minimumHeight),
          child: Align(
            widthFactor: 1,
            heightFactor: 1,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                vertical: BaterikuSpace.space6,
                horizontal: BaterikuSpace.space12,
              ),
              child: Text(
                label,
                style: BaterikuTypography.extended12SemiBoldAuto.toTextStyle(
                  color: text,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class BaterikuNotice extends StatelessWidget {
  const BaterikuNotice({
    super.key,
    required this.kind,
    required this.title,
    required this.message,
    this.liveRegion = false,
  });

  final BaterikuNoticeKind kind;
  final String title;
  final String message;
  final bool liveRegion;

  @override
  Widget build(BuildContext context) {
    final (fill, text, icon) = switch (kind) {
      BaterikuNoticeKind.info => (
        BaterikuFeedbackColors.infoNoticeFill,
        BaterikuLightColors.statusInfoText,
        BaterikuAssets.infoIcon,
      ),
      BaterikuNoticeKind.warning => (
        BaterikuLightColors.statusWarningSurface,
        BaterikuLightColors.statusWarningText,
        BaterikuAssets.helpIcon,
      ),
      BaterikuNoticeKind.error => (
        BaterikuFeedbackColors.errorNoticeFill,
        BaterikuLightColors.statusErrorText,
        BaterikuAssets.infoIcon,
      ),
      BaterikuNoticeKind.success => (
        BaterikuFeedbackColors.successNoticeFill,
        BaterikuLightColors.statusSuccessText,
        BaterikuAssets.checkIcon,
      ),
      BaterikuNoticeKind.neutral => (
        BaterikuSemanticColors.surfaceSoft,
        BaterikuSemanticColors.textPrimary,
        BaterikuAssets.infoIcon,
      ),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: const BorderRadius.all(
          Radius.circular(BaterikuRadius.radius12),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(BaterikuSpace.space12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: BaterikuSpace.space12,
          children: [
            _icon(icon, BaterikuPrimitiveColors.hex181c1d),
            Expanded(
              child: _Message(
                title: title,
                message: message,
                tone: text,
                liveRegion: liveRegion,
                body: BaterikuTypography.bodyDefault,
                gap: BaterikuComponentSizes.noticeTextGap,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The caller controls whether to offer dismissal and announce a new message.
class BaterikuFeedbackBanner extends StatelessWidget {
  const BaterikuFeedbackBanner({
    super.key,
    required this.tone,
    required this.title,
    required this.message,
    this.onDismiss,
    this.dismissLabel = 'Dismiss message',
    this.liveRegion = false,
  });

  final BaterikuBannerTone tone;
  final String title;
  final String message;
  final VoidCallback? onDismiss;
  final String dismissLabel;
  final bool liveRegion;

  @override
  Widget build(BuildContext context) {
    final (fill, text, border, icon) = switch (tone) {
      BaterikuBannerTone.negative => (
        BaterikuFeedbackColors.negativeBannerFill,
        BaterikuFeedbackColors.negativeBannerText,
        BaterikuFeedbackColors.negativeBannerBorder,
        BaterikuAssets.infoIcon,
      ),
      BaterikuBannerTone.informative => (
        BaterikuFeedbackColors.informativeBannerFill,
        BaterikuLightColors.statusInfoText,
        BaterikuLightColors.statusInfoText,
        BaterikuAssets.infoIcon,
      ),
      BaterikuBannerTone.positive => (
        BaterikuFeedbackColors.positiveBannerFill,
        BaterikuLightColors.statusSuccessText,
        BaterikuFeedbackColors.positiveBannerBorder,
        BaterikuAssets.checkCircleIcon,
      ),
    };
    const radius = BorderRadius.all(
      Radius.circular(BaterikuComponentSizes.feedbackBannerRadius),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: radius,
        border: Border.all(color: border, width: BaterikuStroke.stroke1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(BaterikuSpace.space12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: BaterikuSpace.space6,
          children: [
            _icon(icon, tone == BaterikuBannerTone.negative ? border : text),
            Expanded(
              child: _Message(
                title: title,
                message: message,
                tone: text,
                liveRegion: liveRegion,
                body: BaterikuTypography.extended13Regular145pct,
                gap: BaterikuSpace.space6,
              ),
            ),
            if (onDismiss case final dismiss?)
              BaterikuControlAction(
                onActivate: dismiss,
                builder: (context, focused) => Semantics(
                  label: dismissLabel,
                  button: true,
                  onTap: dismiss,
                  child: SizedBox.square(
                    dimension:
                        BaterikuComponentSizes.interfaceIconControlMinimum,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: radius,
                        border: focused
                            ? Border.all(
                                color: BaterikuSemanticColors.borderFocus,
                                width: BaterikuStroke.stroke2,
                              )
                            : null,
                      ),
                      child: Center(
                        child: _icon(
                          BaterikuAssets.closeIcon,
                          tone == BaterikuBannerTone.negative ? border : text,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Widget _icon(String asset, Color color) => SvgPicture.asset(
  asset,
  width: BaterikuComponentSizes.interfaceIconSize,
  height: BaterikuComponentSizes.interfaceIconSize,
  excludeFromSemantics: true,
  colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
);

class _Message extends StatelessWidget {
  const _Message({
    required this.title,
    required this.message,
    required this.tone,
    required this.liveRegion,
    required this.body,
    required this.gap,
  });

  final String title;
  final String message;
  final Color tone;
  final bool liveRegion;
  final BaterikuTextStyleToken body;
  final double gap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: liveRegion,
    label: message.isEmpty
        ? title
        : '${title.endsWith('.') ? title : '$title.'} $message',
    excludeSemantics: true,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: gap,
      children: [
        Text(
          title,
          style: BaterikuTypography.labelField.toTextStyle(color: tone),
        ),
        if (message.isNotEmpty)
          Text(message, style: body.toTextStyle(color: tone)),
      ],
    ),
  );
}
