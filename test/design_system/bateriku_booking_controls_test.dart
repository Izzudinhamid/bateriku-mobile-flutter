import 'dart:ui'
    show CheckedState, SemanticsAction, SemanticsActionEvent, Tristate;

import 'package:bateriku_ui/design_system/theme/bateriku_theme.dart';
import 'package:bateriku_ui/design_system/tokens/bateriku_tokens.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_booking_controls.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget child, {double scale = 1}) => MaterialApp(
  theme: BaterikuTheme.verifiedLight,
  home: Scaffold(
    body: Center(
      child: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: child,
      ),
    ),
  ),
);

Finder _decoration(Finder control, DecorationPosition position) =>
    find.descendant(
      of: control,
      matching: find.byWidgetPredicate(
        (widget) => widget is DecoratedBox && widget.position == position,
      ),
    );

Finder _paint(Finder control) =>
    _decoration(control, DecorationPosition.background);

BoxDecoration _box(WidgetTester tester, Finder finder) =>
    tester.widget<DecoratedBox>(finder).decoration as BoxDecoration;

double _textContrast(Color text, Color fill) =>
    (fill.computeLuminance() + 0.05) / (text.computeLuminance() + 0.05);

void main() {
  testWidgets('shared geometry and approved available and selected paints', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        Wrap(
          children: [
            AppointmentDay(
              weekday: 'Sat',
              date: '21',
              semanticLabel: 'Saturday, 21 November',
              onSelected: () {},
            ),
            TimeSlot(label: '09:00', selected: true, onSelected: () {}),
          ],
        ),
      ),
    );
    final day = find.byType(AppointmentDay);
    final time = find.byType(TimeSlot);
    expect(tester.getSize(day), const Size(48, 50));
    expect(tester.getSize(_paint(day)), const Size(44, 50));
    expect(tester.getSize(_paint(time)), const Size(98, 48));

    for (final (control, selected) in [(day, false), (time, true)]) {
      final paint = _box(tester, _paint(control));
      expect(
        paint.color,
        selected
            ? BaterikuBookingColors.selectedFill
            : BaterikuBookingColors.defaultFill,
      );
      expect(paint.borderRadius, const BorderRadius.all(Radius.circular(8)));
      expect(
        paint.border,
        Border.all(
          color: selected
              ? BaterikuSemanticColors.borderFocus
              : BaterikuSemanticColors.borderControl,
        ),
      );
    }
    for (final (label, token, color) in [
      (
        'Sat',
        BaterikuTypography.captionDefault,
        BaterikuBookingColors.availableLabel,
      ),
      (
        '21',
        BaterikuTypography.labelField,
        BaterikuBookingColors.availableLabel,
      ),
      (
        '09:00',
        BaterikuTypography.labelSmall,
        BaterikuSemanticColors.textPrimary,
      ),
    ]) {
      expect(
        tester.widget<Text>(find.text(label)).style,
        token.toTextStyle(color: color),
      );
    }
  });

  testWidgets('compact time has a 38 px visual and a 48 px pointer target', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      _host(
        TimeSlot(
          label: '09:00',
          size: TimeSlotSize.compact,
          onSelected: () => calls++,
        ),
      ),
    );
    final time = find.byType(TimeSlot);
    expect(tester.getSize(time), const Size(104, 48));
    expect(tester.getSize(_paint(time)), const Size(104, 38));
    await tester.tapAt(tester.getRect(time).topCenter + const Offset(0, 1));
    expect(calls, 1);
  });

  testWidgets(
    'available choices take focus and expose a single semantic action',
    (tester) async {
      final handle = tester.ensureSemantics();
      final dayFocus = FocusNode();
      final slotFocus = FocusNode();
      addTearDown(dayFocus.dispose);
      addTearDown(slotFocus.dispose);
      var dayCalls = 0;
      var slotCalls = 0;
      await tester.pumpWidget(
        _host(
          Wrap(
            children: [
              AppointmentDay(
                weekday: 'Sat',
                date: '21',
                semanticLabel: 'Saturday, 21 November',
                selected: true,
                focusNode: dayFocus,
                onSelected: () => dayCalls++,
              ),
              TimeSlot(
                label: '09:00',
                semanticLabel: 'Nine in the morning',
                focusNode: slotFocus,
                onSelected: () => slotCalls++,
              ),
            ],
          ),
        ),
      );
      final day = tester.getSemantics(
        find.bySemanticsLabel('Saturday, 21 November'),
      );
      expect(
        day.getSemanticsData().flagsCollection.isChecked,
        CheckedState.isTrue,
      );
      expect(
        day.getSemanticsData().flagsCollection.isInMutuallyExclusiveGroup,
        isTrue,
      );
      expect(day.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      dayFocus.requestFocus();
      await tester.pump();
      expect(day.getSemanticsData().flagsCollection.isFocused, Tristate.isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(dayCalls, 1);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(slotFocus.hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      final slot = tester.getSemantics(
        find.bySemanticsLabel('Nine in the morning'),
      );
      tester.binding.performSemanticsAction(
        SemanticsActionEvent(
          type: SemanticsAction.tap,
          viewId: tester.view.viewId,
          nodeId: slot.id,
        ),
      );
      expect(slotCalls, 2);
      handle.dispose();
    },
  );

  testWidgets('only eligible controls draw an outside ring over their state', (
    tester,
  ) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final time = find.byType(TimeSlot);
    Future<void> show({
      required bool selected,
      required BookingAvailability state,
    }) => tester.pumpWidget(
      _host(
        TimeSlot(
          label: '09:00',
          selected: selected,
          availability: state,
          onSelected: () {},
          focusNode: focus,
          size: TimeSlotSize.compact,
        ),
      ),
    );

    await show(selected: false, state: BookingAvailability.available);
    final ring = _decoration(time, DecorationPosition.foreground);
    expect(ring, findsNothing);
    focus.requestFocus();
    await tester.pump();
    expect(
      _box(tester, ring).border,
      Border.all(
        color: BaterikuBookingColors.focusRing,
        width: 2,
        strokeAlign: BorderSide.strokeAlignOutside,
      ),
    );
    expect(_box(tester, _paint(time)).color, BaterikuBookingColors.defaultFill);
    expect(tester.getSize(_paint(time)), const Size(104, 38));

    await show(selected: true, state: BookingAvailability.available);
    expect(ring, findsOneWidget);
    expect(
      _box(tester, _paint(time)).color,
      BaterikuBookingColors.selectedFill,
    );
    expect(
      _box(tester, _paint(time)).border,
      Border.all(color: BaterikuSemanticColors.borderFocus),
    );
    expect(
      tester.widget<Text>(find.text('09:00')).style!.color,
      BaterikuSemanticColors.textPrimary,
    );

    await show(selected: true, state: BookingAvailability.loading);
    expect(ring, findsNothing);
    expect(
      _box(tester, _paint(time)).color,
      BaterikuBookingColors.selectedFill,
    );
  });

  for (final (state, spoken) in [
    (BookingAvailability.disabled, 'Disabled'),
    (BookingAvailability.loading, 'Loading availability'),
    (BookingAvailability.unavailable, 'Unavailable'),
  ]) {
    testWidgets('$state suppresses action and reports the reason', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final focus = FocusNode();
      final dateFocus = FocusNode();
      addTearDown(focus.dispose);
      addTearDown(dateFocus.dispose);
      var calls = 0;
      await tester.pumpWidget(
        _host(
          Wrap(
            children: [
              TimeSlot(
                label: '09:00',
                availability: state,
                onSelected: () => calls++,
                focusNode: focus,
              ),
              AppointmentDay(
                weekday: 'Fri',
                date: '27',
                semanticLabel: 'Friday, 27 November',
                availability: state,
                onSelected: () => calls++,
                focusNode: dateFocus,
              ),
            ],
          ),
        ),
      );
      for (final name in ['09:00', 'Friday, 27 November']) {
        final node = tester
            .getSemantics(find.bySemanticsLabel(name))
            .getSemanticsData();
        expect(node.value, spoken);
        expect(node.flagsCollection.isEnabled, Tristate.isFalse);
        expect(node.hasAction(SemanticsAction.tap), isFalse);
      }
      focus.requestFocus();
      dateFocus.requestFocus();
      await tester.pump();
      expect(focus.hasFocus, isFalse);
      expect(dateFocus.hasFocus, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.tap(find.byType(TimeSlot));
      await tester.tap(find.byType(AppointmentDay));
      expect(calls, 0);

      final (fill, border) = switch (state) {
        BookingAvailability.unavailable => (
          BaterikuBookingColors.unavailableFill,
          BaterikuBookingColors.unavailableBorder,
        ),
        BookingAvailability.disabled => (
          BaterikuBookingColors.disabledFill,
          BaterikuBookingColors.disabledBorder,
        ),
        _ => (
          BaterikuBookingColors.defaultFill,
          BaterikuSemanticColors.borderControl,
        ),
      };
      for (final control in [
        find.byType(TimeSlot),
        find.byType(AppointmentDay),
      ]) {
        final paint = _box(tester, _paint(control));
        expect(paint.color, fill);
        expect(paint.border, Border.all(color: border));
      }
      for (final label in ['09:00', 'Fri', '27']) {
        final style = tester.widget<Text>(find.text(label)).style!;
        expect(
          style.decoration,
          state == BookingAvailability.unavailable && label != 'Fri'
              ? TextDecoration.lineThrough
              : TextDecoration.none,
        );
        if (state != BookingAvailability.loading) {
          expect(style.color, BaterikuBookingColors.inactiveLabel);
          expect(_textContrast(style.color!, fill), greaterThanOrEqualTo(4.5));
        }
      }
      handle.dispose();
    });
  }

  testWidgets('compact layouts grow vertically for long localized text', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const SizedBox(
          width: 132,
          child: Wrap(
            children: [
              AppointmentDay(
                weekday: 'Saturday',
                date: '21',
                semanticLabel: 'Saturday, 21 November',
                onSelected: null,
              ),
              TimeSlot(
                label: '9:00 in the morning',
                size: TimeSlotSize.compact,
                onSelected: null,
              ),
            ],
          ),
        ),
        scale: 2.5,
      ),
    );
    expect(
      tester.getSize(_paint(find.byType(AppointmentDay))).height,
      greaterThan(50),
    );
    expect(
      tester.getSize(_paint(find.byType(TimeSlot))).height,
      greaterThan(38),
    );
    expect(tester.takeException(), isNull);
  });
}
