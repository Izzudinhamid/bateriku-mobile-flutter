import 'package:flutter/widgets.dart';

import '../theme/bateriku_theme.dart';
import '../tokens/bateriku_tokens.dart';
import 'bateriku_control_action.dart';
import 'bateriku_feedback.dart';

class BaterikuServiceTile extends StatelessWidget {
  const BaterikuServiceTile({
    super.key,
    required this.label,
    required this.icon,
    required this.onOpen,
    this.availabilityReason,
    this.focusNode,
  });

  final String label;
  final Widget icon;
  final VoidCallback? onOpen;
  final String? availabilityReason;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: BaterikuComponentSizes.serviceTileWidth,
    child: _CardAction(
      label: [label, ?availabilityReason].join('. '),
      onOpen: onOpen,
      focusNode: focusNode,
      base: const Color(0x00000000),
      builder: (state) => Padding(
        padding: const EdgeInsets.symmetric(
          vertical: BaterikuSpace.space8,
          horizontal: BaterikuSpace.space4,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: BaterikuSpace.space8,
          children: [
            Container(
              width: BaterikuComponentSizes.serviceTileIconWell,
              height: BaterikuComponentSizes.serviceTileIconWell,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: BaterikuLightColors.surfaceBase,
                borderRadius: const BorderRadius.all(
                  Radius.circular(BaterikuRadius.radius16),
                ),
                border: Border.all(
                  color: BaterikuNavigationColors.navigationDivider,
                  width: BaterikuStroke.stroke1,
                ),
              ),
              child: SizedBox.square(
                dimension: state == _CardState.normal
                    ? BaterikuComponentSizes.serviceTileDefaultGlyph
                    : BaterikuComponentSizes.serviceTileInteractionGlyph,
                child: Center(
                  child: SizedBox.square(
                    dimension: BaterikuComponentSizes.interfaceIconSize,
                    child: icon,
                  ),
                ),
              ),
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: BaterikuTypography.bodyComfortable.toTextStyle(
                color: state == _CardState.disabled
                    ? BaterikuSemanticColors.textSecondary
                    : BaterikuSemanticColors.textPrimary,
              ),
            ),
            if (availabilityReason case final reason?)
              Text(
                reason,
                textAlign: TextAlign.center,
                style: BaterikuTypography.captionDefault.toTextStyle(
                  color: BaterikuLightColors.neutral600,
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// The entire card is one action. Use the underlying record ID in the callback.
class BaterikuOrderCard extends StatelessWidget {
  const BaterikuOrderCard({
    super.key,
    required this.category,
    required this.reference,
    required this.status,
    required this.statusLabel,
    required this.item,
    required this.amount,
    required this.onOpen,
    this.metadata,
    this.delivery,
    this.image,
    this.detailsLabel = 'View details',
    this.focusNode,
  });

  final String category;
  final String reference;
  final BaterikuStatusKind status;
  final String statusLabel;
  final String item;
  final String amount;
  final VoidCallback onOpen;
  final String? metadata;
  final String? delivery;
  final Widget? image;
  final String detailsLabel;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final body = BaterikuTypography.bodyComfortable.toTextStyle(
      color: BaterikuSemanticColors.textPrimary,
    );
    final secondary = body.copyWith(color: BaterikuLightColors.neutral600);
    return _CardAction(
      label: [
        category,
        reference,
        statusLabel,
        item,
        ?metadata,
        amount,
        ?delivery,
        detailsLabel,
      ].join('. '),
      onOpen: onOpen,
      focusNode: focusNode,
      builder: (state) => Padding(
        padding: const EdgeInsets.all(BaterikuSpace.space16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: BaterikuSpace.space16,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: BaterikuSpace.space8,
              children: [
                Text(
                  category,
                  style: BaterikuTypography.extended12RegularAuto.toTextStyle(
                    color: BaterikuLightColors.neutral600,
                  ),
                ),
                Text(reference, style: body),
                BaterikuStatusBadge(
                  kind: status,
                  label: statusLabel,
                  minimumHeight:
                      BaterikuComponentSizes.compactStatusBadgeHeight,
                ),
              ],
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: BaterikuSpace.space12,
              children: [
                if (image case final media?)
                  ClipRRect(
                    borderRadius: const BorderRadius.all(
                      Radius.circular(BaterikuRadius.radius8),
                    ),
                    child: SizedBox.square(
                      dimension: BaterikuComponentSizes.orderMediaExtent,
                      child: media,
                    ),
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: BaterikuSpace.space8,
                    children: [
                      Text(item, style: body),
                      if (metadata != null) Text(metadata!, style: secondary),
                      Text(
                        amount,
                        style: BaterikuTypography.bodyInput.toTextStyle(
                          color: BaterikuSemanticColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(
              height: BaterikuStroke.stroke1,
              child: ColoredBox(
                color: BaterikuNavigationColors.navigationDivider,
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: BaterikuComponentSizes.orderActionHeight,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: BaterikuSpace.space8,
                children: [
                  if (delivery != null) Text(delivery!, style: secondary),
                  Text(
                    '$detailsLabel →',
                    textAlign: TextAlign.end,
                    style: BaterikuTypography.labelField.toTextStyle(
                      color: BaterikuSemanticColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class BaterikuCompactProduct extends StatelessWidget {
  const BaterikuCompactProduct({
    super.key,
    required this.brand,
    required this.product,
    required this.amount,
    required this.onOpen,
    this.image,
    this.merchandisingLabel,
    this.rating,
    this.availabilityReason,
    this.focusNode,
  });

  final String brand;
  final String product;
  final String amount;
  final VoidCallback? onOpen;
  final Widget? image;
  final String? merchandisingLabel;
  final String? rating;
  final String? availabilityReason;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) => _CardAction(
    label: [
      brand,
      product,
      amount,
      ?merchandisingLabel,
      ?rating,
      ?availabilityReason,
    ].join('. '),
    onOpen: onOpen,
    focusNode: focusNode,
    builder: (state) {
      final primary = state == _CardState.disabled
          ? BaterikuLightColors.neutral600
          : BaterikuSemanticColors.textPrimary;
      return Padding(
        padding: const EdgeInsets.all(BaterikuSpace.space12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: BaterikuSpace.space8,
          children: [
            if (image != null || merchandisingLabel != null)
              DecoratedBox(
                decoration: const BoxDecoration(
                  color: BaterikuSemanticColors.surfaceCanvas,
                  borderRadius: BorderRadius.all(
                    Radius.circular(BaterikuRadius.radius12),
                  ),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: BaterikuComponentSizes.productMediaHeight,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (image case final media?)
                        ClipRRect(
                          borderRadius: const BorderRadius.all(
                            Radius.circular(BaterikuRadius.radius8),
                          ),
                          child: SizedBox.square(
                            dimension:
                                BaterikuComponentSizes.productImageExtent,
                            child: media,
                          ),
                        ),
                      if (merchandisingLabel case final badge?)
                        DecoratedBox(
                          decoration: const BoxDecoration(
                            color: BaterikuBookingColors.selectedFill,
                            borderRadius: BorderRadius.all(
                              Radius.circular(
                                BaterikuComponentSizes.feedbackSmallRadius,
                              ),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: BaterikuSpace.space4,
                            ),
                            child: Text(
                              badge,
                              textAlign: TextAlign.center,
                              style: BaterikuTypography.captionEmphasis
                                  .toTextStyle(
                                    color: BaterikuSemanticColors.textPrimary,
                                  ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            Text(
              brand,
              style: BaterikuTypography.bodyComfortable.toTextStyle(
                color: BaterikuLightColors.neutral600,
              ),
            ),
            Text(
              product,
              style: BaterikuTypography.labelField.toTextStyle(color: primary),
            ),
            Text(
              amount,
              style: BaterikuTypography.labelAction.toTextStyle(color: primary),
            ),
            if (rating case final value?)
              Text(
                value,
                style: BaterikuTypography.bodyComfortable.toTextStyle(
                  color: BaterikuLightColors.neutral600,
                ),
              ),
            if (availabilityReason case final reason?)
              Text(
                reason,
                style: BaterikuTypography.captionDefault.toTextStyle(
                  color: BaterikuLightColors.neutral600,
                ),
              ),
          ],
        ),
      );
    },
  );
}

enum BaterikuSummaryKind { standard, discount, total }

/// Shows a host-formatted amount without interpreting the quote.
class BaterikuSummaryRow extends StatelessWidget {
  const BaterikuSummaryRow({
    super.key,
    required this.label,
    required this.amount,
    this.kind = BaterikuSummaryKind.standard,
  });

  final String label;
  final String amount;
  final BaterikuSummaryKind kind;

  @override
  Widget build(BuildContext context) {
    final total = kind == BaterikuSummaryKind.total;
    final labelStyle =
        (total
                ? BaterikuTypography.extended16Bold145pct
                : BaterikuTypography.bodyDefault)
            .toTextStyle(
              color: total
                  ? BaterikuSemanticColors.textPrimary
                  : BaterikuSemanticColors.textSecondary,
            );
    final amountStyle = switch (kind) {
      BaterikuSummaryKind.standard =>
        BaterikuTypography.bodyDefault.toTextStyle(
          color: BaterikuSemanticColors.textPrimary,
        ),
      BaterikuSummaryKind.discount => BaterikuTypography.labelField.toTextStyle(
        color: BaterikuLightColors.statusSuccessText,
      ),
      BaterikuSummaryKind.total => labelStyle,
    };
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: '$label. $amount',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        spacing: BaterikuSpace.space12,
        children: [
          Expanded(flex: 3, child: Text(label, style: labelStyle)),
          Flexible(
            flex: 2,
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Text(amount, textAlign: TextAlign.end, style: amountStyle),
            ),
          ),
        ],
      ),
    );
  }
}

enum _CardState { normal, pressed, focused, disabled }

class _CardAction extends StatefulWidget {
  const _CardAction({
    required this.label,
    required this.onOpen,
    required this.builder,
    this.focusNode,
    this.base = BaterikuLightColors.surfaceBase,
  });

  final String label;
  final VoidCallback? onOpen;
  final FocusNode? focusNode;
  final Color base;
  final Widget Function(_CardState state) builder;

  @override
  State<_CardAction> createState() => _CardActionState();
}

class _CardActionState extends State<_CardAction> {
  int? _pressedPointer;

  @override
  void didUpdateWidget(_CardAction oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onOpen == null) _pressedPointer = null;
  }

  void _release(PointerEvent event) {
    if (_pressedPointer == event.pointer) {
      setState(() => _pressedPointer = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final open = widget.onOpen;
    return BaterikuControlAction(
      onActivate: open,
      focusNode: widget.focusNode,
      builder: (context, focused) {
        final state = open == null
            ? _CardState.disabled
            : _pressedPointer != null
            ? _CardState.pressed
            : focused
            ? _CardState.focused
            : _CardState.normal;
        return Semantics(
          excludeSemantics: true,
          label: widget.label,
          button: true,
          enabled: open != null,
          focusable: open != null,
          focused: focused,
          onTap: open,
          child: Listener(
            onPointerDown: open == null
                ? null
                : (event) => setState(() => _pressedPointer ??= event.pointer),
            onPointerUp: _release,
            onPointerCancel: _release,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: switch (state) {
                  _CardState.pressed => BaterikuSemanticColors.surfaceSoft,
                  _CardState.disabled => BaterikuSemanticColors.surfaceCanvas,
                  _ => widget.base,
                },
                borderRadius: const BorderRadius.all(
                  Radius.circular(BaterikuRadius.radius12),
                ),
                border: focused
                    ? Border.all(
                        color: BaterikuSemanticColors.borderFocus,
                        width: BaterikuStroke.stroke2,
                      )
                    : null,
              ),
              child: widget.builder(state),
            ),
          ),
        );
      },
    );
  }
}
