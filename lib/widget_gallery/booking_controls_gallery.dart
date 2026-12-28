import 'package:material_ui/material_ui.dart';

import '../design_system/tokens/bateriku_tokens.dart';
import '../design_system/widgets/bateriku_booking_controls.dart';
import '../design_system/widgets/bateriku_bottom_sheet.dart';
import '../design_system/widgets/bateriku_button.dart';
import '../design_system/widgets/bateriku_dropdown_field.dart';
import '../design_system/widgets/bateriku_stacked_footer.dart';
import '../design_system/widgets/bateriku_text_field.dart';
import '../design_system/widgets/bateriku_toggle_controls.dart';
import 'booking_controls_fixture.dart';

class BookingControlsGallery extends StatefulWidget {
  const BookingControlsGallery({super.key});

  @override
  State<BookingControlsGallery> createState() => _BookingControlsGalleryState();
}

class _BookingControlsGalleryState extends State<BookingControlsGallery> {
  static const _textScales = [
    BaterikuDropdownOption(value: 1.0, label: '1.0x'),
    BaterikuDropdownOption(value: 1.25, label: '1.25x'),
    BaterikuDropdownOption(value: 1.5, label: '1.5x'),
    BaterikuDropdownOption(value: 2.0, label: '2.0x'),
  ];

  final _fixture = BookingControlsFixture();
  final _note = TextEditingController();
  final _requests = <DemoAvailabilityRequest>[];
  final _slotFocus = <DemoSlotKey, FocusNode>{};
  final _dayFocus = {
    for (final day in DemoAppointmentDay.values) day: FocusNode(),
  };
  bool _compact = false;
  double _textScale = 1.0;
  String? _refreshMessage;

  @override
  void dispose() {
    _note.dispose();
    for (final node in [..._slotFocus.values, ..._dayFocus.values]) {
      node.dispose();
    }
    super.dispose();
  }

  void _startRefresh() => setState(() {
    _requests.add(_fixture.startRefresh());
    _refreshMessage = null;
  });

  void _deliverResponse(int index) => setState(() {
    final applied = _fixture.deliverRefresh(_requests.removeAt(index));
    _refreshMessage = applied
        ? 'Availability updated.'
        : 'Stale availability response ignored.';
  });

  void _focusReplacement() {
    final slot = _fixture.slots.firstWhere(
      (slot) => slot.status == DemoSlotStatus.available,
    );
    final node = _slotFocus[slot.key]!;
    node.requestFocus();
    if (node.context case final context?) Scrollable.ensureVisible(context);
  }

  void _openReview() {
    final selection = _fixture.selection;
    if (selection == null) return;
    final slot = _fixture.slots.firstWhere((slot) => slot.key == selection);
    BaterikuBottomSheet.show<void>(
      context,
      // The production scrim is open under DS-19.
      barrierColor: Colors.transparent,
      sheet: BaterikuBottomSheet(
        title: 'Review selection',
        summary:
            '${_fixture.workshop.label} · ${_fixture.day.fullDate} · ${slot.label}',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final heading = Theme.of(context).textTheme.titleMedium;
    final dayCards = [
      for (final day in DemoAppointmentDay.values)
        _BookingExample(
          label: _fixture.day == day ? 'Selected' : 'Available',
          focusNode: _dayFocus[day],
          child: AppointmentDay(
            weekday: day.weekday,
            date: day.date,
            semanticLabel: day.fullDate,
            selected: _fixture.day == day,
            focusNode: _dayFocus[day],
            onSelected: () => setState(() {
              _fixture.selectDay(day);
              _refreshMessage = null;
            }),
          ),
        ),
      const _BookingExample(
        label: 'Unavailable',
        child: AppointmentDay(
          weekday: 'Sun',
          date: '29',
          semanticLabel: 'Sunday, 29 November 2026',
          onSelected: null,
          availability: BookingAvailability.unavailable,
        ),
      ),
      const _BookingExample(
        label: 'Disabled',
        child: AppointmentDay(
          weekday: 'Mon',
          date: '30',
          semanticLabel: 'Monday, 30 November 2026',
          onSelected: null,
          availability: BookingAvailability.disabled,
        ),
      ),
    ];
    final content = Column(
      key: const ValueKey('booking-fixture'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: BaterikuSpace.space12,
      children: [
        BaterikuDropdownField<DemoWorkshop>(
          label: 'Workshop',
          value: _fixture.workshop,
          options: [
            for (final workshop in DemoWorkshop.values)
              BaterikuDropdownOption(value: workshop, label: workshop.label),
          ],
          onChanged: (workshop) => setState(() {
            _fixture.selectWorkshop(workshop);
            _refreshMessage = null;
          }),
        ),
        Text('AppointmentDay', style: heading),
        _BookingExamples(
          minWidth: _BookingExamples.dayWidth,
          children: dayCards,
        ),
        Text(
          _compact ? 'TimeSlot · compact' : 'TimeSlot · shared',
          style: heading,
        ),
        _BookingExamples(
          children: [for (final slot in _fixture.slots) _timeExample(slot)],
        ),
        if (_fixture.isRefreshing)
          Semantics(
            liveRegion: true,
            child: const Text('Loading availability…'),
          ),
        if (_refreshMessage case final message?)
          Semantics(liveRegion: true, child: Text(message)),
        if (_fixture.needsReplacement) ...[
          Semantics(
            liveRegion: true,
            child: Text('Slot no longer available', style: heading),
          ),
          const Text('Choose another time. Your booking note is kept.'),
          BaterikuButton(
            label: 'Choose another time',
            onPressed: _fixture.isRefreshing ? null : _focusReplacement,
          ),
        ],
        BaterikuTextField(
          label: 'Booking note',
          controller: _note,
          placeholder: 'Enter a note to test recovery',
        ),
        Text('Availability refresh', style: heading),
        const Text(
          'Select 11:00 at Petaling Jaya, then refresh to see it expire. '
          'KL Central keeps its 11:00 slot. Start two refreshes or change '
          'workshop before delivering a response to test stale replies.',
        ),
        BaterikuButton(
          label: 'Start mock refresh',
          variant: ButtonVariant.secondary,
          onPressed: _startRefresh,
        ),
        if (_requests.isNotEmpty) ...[
          BaterikuButton(
            label: 'Deliver oldest response',
            variant: ButtonVariant.secondary,
            onPressed: () => _deliverResponse(0),
          ),
          if (_requests.length > 1)
            BaterikuButton(
              label: 'Deliver latest response',
              variant: ButtonVariant.secondary,
              onPressed: () => _deliverResponse(_requests.length - 1),
            ),
        ],
        BaterikuStackedFooter(
          primary: BaterikuFooterAction(
            label: 'Review selection',
            onPressed: _fixture.selection == null || _fixture.isRefreshing
                ? null
                : _openReview,
          ),
          secondary: BaterikuFooterAction(
            label: 'Hide keyboard',
            onPressed: () => FocusManager.instance.primaryFocus?.unfocus(),
          ),
        ),
      ],
    );
    return ColoredBox(
      color: colors.surface,
      child: ListView(
        padding: const EdgeInsets.all(BaterikuSpace.space16),
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: BaterikuSpace.space12,
            children: [
              Text(
                'Booking Controls',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              BaterikuSwitch(
                label: 'Compact layout',
                value: _compact,
                onChanged: (value) => setState(() => _compact = value),
              ),
              BaterikuDropdownField<double>(
                label: 'Text scaling',
                options: _textScales,
                value: _textScale,
                onChanged: (value) => setState(() => _textScale = value),
              ),
              BaterikuButton(
                label: 'Reset preview settings',
                variant: ButtonVariant.secondary,
                onPressed: () => setState(() {
                  _compact = false;
                  _textScale = 1.0;
                }),
              ),
              Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  // Compact width is a Gallery fixture, independent of scale.
                  constraints: BoxConstraints(
                    maxWidth: _compact ? 320 : double.infinity,
                  ),
                  child: MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(textScaler: TextScaler.linear(_textScale)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: BaterikuSpace.space24,
                      children: [
                        content,
                        _BookingStatePreviews(
                          timeSize: _compact
                              ? TimeSlotSize.compact
                              : TimeSlotSize.shared,
                        ),
                      ],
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

  Widget _timeExample(DemoTimeSlot slot) {
    final selected = _fixture.selection == slot.key;
    final availability = switch (slot.status) {
      DemoSlotStatus.available when _fixture.isRefreshing =>
        BookingAvailability.loading,
      DemoSlotStatus.available => BookingAvailability.available,
      DemoSlotStatus.disabled => BookingAvailability.disabled,
      DemoSlotStatus.unavailable => BookingAvailability.unavailable,
    };
    final label = switch (availability) {
      BookingAvailability.available => selected ? 'Selected' : 'Available',
      BookingAvailability.disabled => 'Disabled',
      BookingAvailability.loading =>
        selected ? 'Selected · Loading' : 'Loading',
      BookingAvailability.unavailable => 'Unavailable',
    };
    final focus = _slotFocus.putIfAbsent(slot.key, FocusNode.new);
    return _BookingExample(
      key: ValueKey(slot.key),
      label: label,
      focusNode: focus,
      child: TimeSlot(
        label: slot.label,
        semanticLabel: '${slot.label}, ${_fixture.workshop.label}',
        onSelected: () => setState(() => _fixture.selectSlot(slot.key)),
        availability: availability,
        selected: selected,
        focusNode: focus,
        size: _compact ? TimeSlotSize.compact : TimeSlotSize.shared,
      ),
    );
  }
}

class _BookingStatePreviews extends StatelessWidget {
  const _BookingStatePreviews({required this.timeSize});

  final TimeSlotSize timeSize;

  static const _states = [
    ('Available', BookingAvailability.available, false),
    ('Selected', BookingAvailability.available, true),
    ('Unavailable', BookingAvailability.unavailable, false),
    ('Disabled', BookingAvailability.disabled, false),
    ('Loading', BookingAvailability.loading, false),
  ];

  @override
  Widget build(BuildContext context) {
    final heading = Theme.of(context).textTheme.titleMedium;
    return Column(
      key: const ValueKey('booking-state-previews'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: BaterikuSpace.space12,
      children: [
        Text('State previews', style: heading),
        const Text('Tap a selectable specimen or use Tab to check focus.'),
        const Text('AppointmentDay'),
        _BookingExamples(
          minWidth: _BookingExamples.dayWidth,
          children: [
            for (final (label, availability, selected) in _states)
              _BookingExample(
                label: label,
                child: AppointmentDay(
                  weekday: 'Fri',
                  date: '27',
                  semanticLabel: 'Friday, 27 November 2026',
                  onSelected: () {},
                  availability: availability,
                  selected: selected,
                ),
              ),
          ],
        ),
        const Text('TimeSlot'),
        _BookingExamples(
          children: [
            for (final (label, availability, selected) in _states)
              _BookingExample(
                label: label,
                child: TimeSlot(
                  label: '09:00',
                  size: timeSize,
                  onSelected: () {},
                  availability: availability,
                  selected: selected,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _BookingExamples extends StatelessWidget {
  const _BookingExamples({
    required this.children,
    this.minWidth = BaterikuComponentSizes.timeSlotCompactWidth,
  });

  static const dayWidth =
      BaterikuComponentSizes.appointmentDayReferenceWidth +
      BaterikuSpace.space32;

  final List<Widget> children;
  final double minWidth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const gap = BaterikuSpace.space12;
      final available = constraints.maxWidth + gap;
      final columns = (available / (minWidth + gap)).floor().clamp(
        1,
        children.length,
      );
      final width = available / columns - gap;
      return Wrap(
        spacing: gap,
        runSpacing: BaterikuSpace.space16,
        children: [
          for (final child in children)
            SizedBox(key: child.key, width: width, child: child),
        ],
      );
    },
  );
}

/// The approved state captions are Gallery annotations outside the artwork.
class _BookingExample extends StatelessWidget {
  const _BookingExample({
    super.key,
    required this.label,
    required this.child,
    this.focusNode,
  });

  final String label;
  final Widget child;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    spacing: BaterikuSpace.space8,
    children: [
      child,
      ExcludeSemantics(child: Text(label, textAlign: TextAlign.center)),
      if (focusNode case final node?)
        ListenableBuilder(
          listenable: node,
          builder: (context, _) => ExcludeSemantics(
            child: Visibility(
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              visible: node.hasFocus,
              child: const Text('Focus'),
            ),
          ),
        ),
    ],
  );
}
