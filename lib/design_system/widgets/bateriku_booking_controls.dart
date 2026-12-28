import 'package:flutter/widgets.dart';

import '../theme/bateriku_theme.dart';
import '../tokens/bateriku_tokens.dart';
import 'bateriku_control_action.dart';

enum BookingAvailability { available, disabled, loading, unavailable }

enum TimeSlotSize { shared, compact }

/// One date in a group of appointment choices. Pass a full, localized date
/// for assistive technology, and keep selection in the calling widget.
class AppointmentDay extends StatelessWidget {
  const AppointmentDay({
    super.key,
    required this.weekday,
    required this.date,
    required this.semanticLabel,
    required this.onSelected,
    this.selected = false,
    this.availability = BookingAvailability.available,
    this.statusLabel,
    this.focusNode,
  });

  final String weekday;
  final String date;
  final String semanticLabel;
  final VoidCallback? onSelected;
  final bool selected;
  final BookingAvailability availability;
  final String? statusLabel;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) => _BookingChoice(
    width: BaterikuComponentSizes.appointmentDayReferenceWidth,
    height: BaterikuComponentSizes.appointmentDayReferenceHeight,
    semanticLabel: semanticLabel,
    onSelected: onSelected,
    selected: selected,
    availability: availability,
    statusLabel: statusLabel,
    focusNode: focusNode,
    labelsBuilder: (color, decoration) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          weekday,
          textAlign: TextAlign.center,
          style: BaterikuTypography.captionDefault.toTextStyle(
            color: color ?? BaterikuSemanticColors.textSecondary,
          ),
        ),
        Text(
          date,
          textAlign: TextAlign.center,
          style: BaterikuTypography.labelField
              .toTextStyle(color: color ?? BaterikuSemanticColors.textPrimary)
              .copyWith(decoration: decoration),
        ),
      ],
    ),
  );
}

/// One time in a group of slot choices. The caller owns stable slot identity,
/// status and selection, and supplies localized text for the service.
class TimeSlot extends StatelessWidget {
  const TimeSlot({
    super.key,
    required this.label,
    required this.onSelected,
    this.semanticLabel,
    this.selected = false,
    this.availability = BookingAvailability.available,
    this.statusLabel,
    this.focusNode,
    this.size = TimeSlotSize.shared,
  });

  final String label;
  final String? semanticLabel;
  final VoidCallback? onSelected;
  final bool selected;
  final BookingAvailability availability;
  final String? statusLabel;
  final FocusNode? focusNode;
  final TimeSlotSize size;

  @override
  Widget build(BuildContext context) => _BookingChoice(
    width: switch (size) {
      TimeSlotSize.shared => BaterikuComponentSizes.timeSlotReferenceWidth,
      TimeSlotSize.compact => BaterikuComponentSizes.timeSlotCompactWidth,
    },
    height: switch (size) {
      TimeSlotSize.shared => BaterikuComponentSizes.timeSlotReferenceHeight,
      TimeSlotSize.compact => BaterikuComponentSizes.timeSlotCompactHeight,
    },
    semanticLabel: semanticLabel ?? label,
    onSelected: onSelected,
    selected: selected,
    availability: availability,
    statusLabel: statusLabel,
    focusNode: focusNode,
    labelsBuilder: (color, decoration) => Text(
      label,
      textAlign: TextAlign.center,
      style: BaterikuTypography.labelSmall
          .toTextStyle(color: color ?? BaterikuSemanticColors.textPrimary)
          .copyWith(decoration: decoration),
    ),
  );
}

class _BookingChoice extends StatelessWidget {
  const _BookingChoice({
    required this.width,
    required this.height,
    required this.semanticLabel,
    required this.onSelected,
    required this.selected,
    required this.availability,
    required this.statusLabel,
    required this.focusNode,
    required this.labelsBuilder,
  });

  final double width;
  final double height;
  final String semanticLabel;
  final VoidCallback? onSelected;
  final bool selected;
  final BookingAvailability availability;
  final String? statusLabel;
  final FocusNode? focusNode;
  final Widget Function(Color? color, TextDecoration? decoration) labelsBuilder;

  @override
  Widget build(BuildContext context) {
    final effectiveAvailability =
        availability == BookingAvailability.available && onSelected == null
        ? BookingAvailability.disabled
        : availability;
    final activate = effectiveAvailability == BookingAvailability.available
        ? onSelected
        : null;
    final state =
        statusLabel ??
        switch (effectiveAvailability) {
          BookingAvailability.available => null,
          BookingAvailability.disabled => 'Disabled',
          BookingAvailability.loading => 'Loading availability',
          BookingAvailability.unavailable => 'Unavailable',
        };
    final (fill, border, labelColor) = switch (effectiveAvailability) {
      BookingAvailability.unavailable => (
        BaterikuBookingColors.unavailableFill,
        BaterikuBookingColors.unavailableBorder,
        BaterikuBookingColors.inactiveLabel,
      ),
      BookingAvailability.disabled => (
        BaterikuBookingColors.disabledFill,
        BaterikuBookingColors.disabledBorder,
        BaterikuBookingColors.inactiveLabel,
      ),
      _ when selected => (
        BaterikuBookingColors.selectedFill,
        BaterikuSemanticColors.borderFocus,
        null,
      ),
      BookingAvailability.loading => (
        BaterikuBookingColors.defaultFill,
        BaterikuSemanticColors.borderControl,
        null,
      ),
      BookingAvailability.available => (
        BaterikuBookingColors.defaultFill,
        BaterikuSemanticColors.borderControl,
        BaterikuBookingColors.availableLabel,
      ),
    };
    const radius = BorderRadius.all(Radius.circular(BaterikuRadius.radius8));
    return BaterikuControlAction(
      focusNode: focusNode,
      onActivate: activate,
      builder: (context, focused) => Semantics(
        excludeSemantics: true,
        label: semanticLabel,
        value: state,
        checked: selected,
        inMutuallyExclusiveGroup: true,
        enabled: activate != null,
        focusable: activate != null,
        focused: focused,
        onTap: activate,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: BaterikuComponentSizes.timeSlotReferenceHeight,
            minHeight: BaterikuComponentSizes.timeSlotReferenceHeight,
          ),
          child: Align(
            widthFactor: 1,
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: width, minHeight: height),
              child: Container(
                foregroundDecoration: focused
                    ? BoxDecoration(
                        borderRadius: radius,
                        border: Border.all(
                          color: BaterikuBookingColors.focusRing,
                          width: BaterikuStroke.stroke2,
                          strokeAlign: BorderSide.strokeAlignOutside,
                        ),
                      )
                    : null,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: fill,
                    borderRadius: radius,
                    border: Border.all(
                      color: border,
                      width: BaterikuStroke.stroke1,
                    ),
                  ),
                  child: Align(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: Padding(
                      padding: const EdgeInsets.all(BaterikuSpace.space4),
                      child: labelsBuilder(
                        labelColor,
                        effectiveAvailability == BookingAvailability.unavailable
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
