import 'package:bateriku_ui/widget_gallery/booking_controls_fixture.dart';
import 'package:flutter_test/flutter_test.dart';

DemoTimeSlot _slot(BookingControlsFixture fixture, String label) =>
    fixture.slots.singleWhere((slot) => slot.label == label);

void main() {
  test('later refresh wins and an older reply cannot replace it', () {
    final fixture = BookingControlsFixture();
    final morning = _slot(fixture, '11:00').key;
    fixture.selectSlot(morning);
    final old = fixture.startRefresh();
    final latest = fixture.startRefresh();

    expect(fixture.deliverRefresh(old), isFalse);
    expect(fixture.isRefreshing, isTrue);
    expect(fixture.selection, morning);
    expect(fixture.deliverRefresh(latest), isTrue);
    expect(fixture.deliverRefresh(old), isFalse);
    expect(fixture.selection, isNull);
    expect(fixture.needsReplacement, isTrue);
  });

  test('CAR-08 expires only the affected fulfilment and backend identity', () {
    final fixture = BookingControlsFixture();
    final taken = _slot(fixture, '11:00').key;
    fixture.selectSlot(taken);
    expect(fixture.deliverRefresh(fixture.startRefresh()), isTrue);
    fixture.selectSlot(taken);
    expect(fixture.selection, isNull);
    expect(fixture.needsReplacement, isTrue);

    fixture.selectWorkshop(DemoWorkshop.klCentral);
    final alternative = _slot(fixture, '11:00').key;
    expect(alternative.slotId, taken.slotId);
    expect(alternative, isNot(taken));
    fixture.selectSlot(taken);
    expect(fixture.selection, isNull);
    fixture.selectSlot(alternative);
    expect(fixture.selection, alternative);
    fixture.selectWorkshop(DemoWorkshop.petalingJaya);
    expect(fixture.selection, isNull);
    expect(_slot(fixture, '11:00').status, DemoSlotStatus.unavailable);
  });

  test(
    'context switch rejects old request and restores a still valid choice',
    () {
      final fixture = BookingControlsFixture();
      final early = _slot(fixture, '09:00').key;
      fixture.selectSlot(early);
      final old = fixture.startRefresh();
      fixture.selectDay(DemoAppointmentDay.saturday);
      final current = fixture.startRefresh();
      expect(fixture.deliverRefresh(old), isFalse);
      expect(fixture.selection, isNull);
      expect(fixture.deliverRefresh(current), isTrue);
      fixture.selectDay(DemoAppointmentDay.friday);
      expect(fixture.selection, early);
      expect(fixture.deliverRefresh(fixture.startRefresh()), isTrue);
      expect(fixture.selection, early);
      expect(fixture.needsReplacement, isFalse);
    },
  );

  test(
    'unavailable, disabled and pending slots ignore attempted selection',
    () {
      final fixture = BookingControlsFixture();
      fixture.selectSlot(_slot(fixture, '14:00').key);
      fixture.selectSlot(_slot(fixture, '16:00').key);
      expect(fixture.selection, isNull);
      final pending = fixture.startRefresh();
      fixture.selectSlot(_slot(fixture, '09:00').key);
      expect(fixture.selection, isNull);
      fixture.deliverRefresh(pending);
      final replacement = _slot(fixture, '09:00').key;
      fixture.selectSlot(replacement);
      expect(fixture.selection, replacement);
    },
  );
}
