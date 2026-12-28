import 'package:bateriku_ui/design_system/widgets/bateriku_booking_controls.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_bottom_sheet.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_text_field.dart';
import 'package:bateriku_ui/widget_gallery/booking_controls_gallery.dart';
import 'package:bateriku_ui/widget_gallery/widget_gallery_app.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _gallery = WidgetGalleryApp(
  initialSection: GallerySection.bookingControls,
);

Finder _inGallery(Finder matching) => find.descendant(
  of: find.byType(BookingControlsGallery),
  matching: matching,
);

final _fixture = find.byKey(const ValueKey('booking-fixture'));

Finder _inFixture(Finder matching) =>
    find.descendant(of: _fixture, matching: matching);

Finder _time(String label) => _inFixture(find.widgetWithText(TimeSlot, label));

double _previewScale(WidgetTester tester) =>
    MediaQuery.textScalerOf(tester.element(_time('09:00'))).scale(12) / 12;

Future<void> _tapText(
  WidgetTester tester,
  String label, {
  bool inFixture = false,
}) async {
  final text = find.text(label);
  final target = inFixture ? _inFixture(text) : _inGallery(text);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'the Booking Controls tab exposes the shared controls and recovery',
    (tester) async {
      await tester.pumpWidget(_gallery);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(Tab, 'Booking Controls'), findsOneWidget);
      expect(_inFixture(find.byType(AppointmentDay)), findsNWidgets(4));
      expect(_inFixture(find.byType(TimeSlot)), findsNWidgets(4));

      final noteInput = _inGallery(find.byType(EditableText));
      await tester.ensureVisible(noteInput);
      await tester.enterText(noteInput, 'Blue vehicle beside the entrance');
      await _tapText(tester, '11:00', inFixture: true);
      expect(tester.widget<TimeSlot>(_time('11:00')).selected, isTrue);
      await _tapText(tester, 'Start mock refresh');
      await _tapText(tester, 'Start mock refresh');
      expect(find.text('Loading availability…'), findsOneWidget);
      expect(
        tester.widget<TimeSlot>(_time('11:00')).availability,
        BookingAvailability.loading,
      );
      await _tapText(tester, 'Deliver oldest response');
      expect(find.text('Stale availability response ignored.'), findsOneWidget);
      expect(tester.widget<TimeSlot>(_time('11:00')).selected, isTrue);
      await _tapText(tester, 'Deliver oldest response');
      expect(find.text('Slot no longer available'), findsOneWidget);
      expect(tester.widget<TimeSlot>(_time('11:00')).selected, isFalse);
      expect(
        tester.widget<TimeSlot>(_time('11:00')).availability,
        BookingAvailability.unavailable,
      );
      final note = tester.widget<BaterikuTextField>(
        find.byType(BaterikuTextField),
      );
      expect(note.controller!.text, 'Blue vehicle beside the entrance');

      await _tapText(tester, 'Choose another time');
      expect(
        tester.widget<TimeSlot>(_time('09:00')).focusNode!.hasFocus,
        isTrue,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(tester.widget<TimeSlot>(_time('09:00')).selected, isTrue);
      expect(find.text('Slot no longer available'), findsNothing);

      await _tapText(tester, 'Petaling Jaya');
      await _tapText(tester, 'KL Central');
      await _tapText(tester, '11:00', inFixture: true);
      expect(tester.widget<TimeSlot>(_time('11:00')).selected, isTrue);
      expect(note.controller!.text, 'Blue vehicle beside the entrance');
      await _tapText(tester, 'Review selection');
      expect(find.byType(BaterikuBottomSheet), findsOneWidget);
      expect(find.textContaining('KL Central · Friday'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(BaterikuBottomSheet), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'preview width and text scale are independent and reset keeps the draft',
    (tester) async {
      await tester.pumpWidget(_gallery);
      await tester.pumpAndSettle();
      final noteField = find.byType(BaterikuTextField);
      final fullWidth = tester.getSize(noteField).width;
      expect(fullWidth, greaterThan(320));
      expect(_previewScale(tester), 1.0);
      expect(tester.widget<TimeSlot>(_time('09:00')).size, TimeSlotSize.shared);

      await _tapText(tester, 'Compact layout');
      expect(tester.getSize(noteField).width, 320);
      expect(_previewScale(tester), 1.0);
      expect(
        tester.widget<TimeSlot>(_time('09:00')).size,
        TimeSlotSize.compact,
      );
      await _tapText(tester, 'Compact layout');
      expect(tester.getSize(noteField).width, fullWidth);

      var selectedScale = '1.0x';
      for (final (label, scale) in [
        ('1.25x', 1.25),
        ('1.5x', 1.5),
        ('2.0x', 2.0),
      ]) {
        await _tapText(tester, selectedScale);
        await _tapText(tester, label);
        selectedScale = label;
        expect(_previewScale(tester), scale);
        expect(tester.getSize(noteField).width, fullWidth);
        expect(
          tester.widget<TimeSlot>(_time('09:00')).size,
          TimeSlotSize.shared,
        );
      }

      await _tapText(tester, 'Compact layout');
      expect(tester.getSize(noteField).width, 320);
      expect(_previewScale(tester), 2.0);
      await _tapText(tester, '11:00', inFixture: true);
      expect(tester.widget<TimeSlot>(_time('11:00')).selected, isTrue);
      final noteInput = _inGallery(find.byType(EditableText));
      await tester.ensureVisible(noteInput);
      await tester.enterText(noteInput, 'Keep this note');
      await tester.pumpAndSettle();
      await _tapText(tester, 'Reset preview settings');

      expect(tester.getSize(noteField).width, fullWidth);
      expect(_previewScale(tester), 1.0);
      expect(tester.widget<TimeSlot>(_time('11:00')).size, TimeSlotSize.shared);
      expect(tester.widget<TimeSlot>(_time('11:00')).selected, isTrue);
      expect(
        tester.widget<EditableText>(noteInput).controller.text,
        'Keep this note',
      );
      expect(_inGallery(find.text('1.0x')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'compact preview scrolls and keeps the form usable with the IME',
    (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_gallery);
      await tester.pumpAndSettle();
      await _tapText(tester, 'Compact layout');
      await _tapText(tester, '1.0x');
      await _tapText(tester, '2.0x');
      expect(
        tester.widget<TimeSlot>(_time('09:00')).size,
        TimeSlotSize.compact,
      );
      expect(_previewScale(tester), 2.0);
      final noteInput = _inGallery(find.byType(EditableText));
      await tester.ensureVisible(noteInput);
      await tester.enterText(noteInput, 'Compact booking note');
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      await tester.pumpAndSettle();
      await _tapText(tester, 'Hide keyboard');
      expect(
        tester.widget<EditableText>(noteInput).focusNode.hasFocus,
        isFalse,
      );
      expect(
        tester.widget<EditableText>(noteInput).controller.text,
        'Compact booking note',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('state specimens align and keep captions below each control', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(402, 874);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_gallery);
    await tester.pumpAndSettle();
    final fixtureDates = _inFixture(find.byType(AppointmentDay));
    expect({
      for (var i = 0; i < 4; i++) tester.getTopLeft(fixtureDates.at(i)).dy,
    }, hasLength(1));
    final states = find.byKey(const ValueKey('booking-state-previews'));
    Finder specimens(Type type) =>
        find.descendant(of: states, matching: find.byType(type));
    expect(specimens(AppointmentDay), findsNWidgets(5));
    expect(specimens(TimeSlot), findsNWidgets(5));
    final dates = tester.widgetList<AppointmentDay>(specimens(AppointmentDay));
    final times = tester.widgetList<TimeSlot>(specimens(TimeSlot));
    expect(
      dates.map((date) => date.availability).toSet(),
      BookingAvailability.values.toSet(),
    );
    expect(
      times.map((time) => time.availability).toSet(),
      BookingAvailability.values.toSet(),
    );
    expect(dates.where((date) => date.selected), hasLength(1));
    expect(times.where((time) => time.selected), hasLength(1));
    final labels = find.descendant(
      of: states,
      matching: find.text('Available'),
    );
    expect(labels, findsNWidgets(2));
    final firstDate = tester.getRect(specimens(AppointmentDay).first);
    final firstLabel = tester.getRect(labels.first);
    expect(firstLabel.center.dx, firstDate.center.dx);
    expect(firstLabel.top - firstDate.bottom, greaterThanOrEqualTo(8));
  });
}
