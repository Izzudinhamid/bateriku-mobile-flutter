import 'dart:ui' show SemanticsAction, Tristate;

import 'package:bateriku_ui/design_system/widgets/bateriku_booking_controls.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_button.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_cards.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_progress.dart';
import 'package:bateriku_ui/screen_state_preview/state_preview_app.dart';
import 'package:bateriku_ui/screen_state_preview/state_preview_booking.dart';
import 'package:bateriku_ui/screen_state_preview/state_preview_orders.dart';
import 'package:bateriku_ui/screen_state_preview/state_preview_progress.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Finder _button(Type page, String label) => find.descendant(
  of: find.byType(page),
  matching: find.byWidgetPredicate(
    (widget) => widget is BaterikuButton && widget.label == label,
  ),
);

Future<void> _tap(WidgetTester tester, Type page, String label) async {
  final target = _button(page, label);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _tab(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

Future<void> _selectSlot(WidgetTester tester) async {
  final slot = find.byType(TimeSlot);
  await tester.ensureVisible(slot);
  await tester.pumpAndSettle();
  await tester.tap(slot);
  await tester.pumpAndSettle();
}

bool _submitEnabled(WidgetTester tester) =>
    tester
        .widget<BaterikuButton>(_button(StatePreviewBooking, 'Submit booking'))
        .onPressed !=
    null;

void main() {
  testWidgets(
    'data feedback distinguishes confirmed empty, failure, retry and retained offline',
    (tester) async {
      await tester.pumpWidget(const StatePreviewApp());
      await tester.pumpAndSettle();
      expect(find.text('Initial'), findsOneWidget);
      await _tap(tester, StatePreviewOrders, 'Load customer fixture');
      expect(find.text('Customer A fixture'), findsOneWidget);
      await _tap(tester, StatePreviewOrders, 'Start / refresh orders');
      expect(find.text('Loading'), findsOneWidget);
      await _tap(tester, StatePreviewOrders, 'Complete empty');
      expect(find.text('Empty'), findsOneWidget);
      await _tap(tester, StatePreviewOrders, 'Complete error');
      expect(find.text('Error'), findsOneWidget);
      expect(find.text('Empty'), findsNothing);
      expect(find.text('Customer A fixture'), findsOneWidget);
      expect(find.text('Public services remain usable.'), findsOneWidget);
      await _tap(tester, StatePreviewOrders, 'Retry section');
      expect(find.text('Loading'), findsOneWidget);
      await _tap(tester, StatePreviewOrders, 'Complete success');
      expect(find.byType(BaterikuOrderCard), findsOneWidget);
      await _tap(tester, StatePreviewOrders, 'Start / refresh orders');
      expect(find.text('Refreshing'), findsOneWidget);
      expect(find.byType(BaterikuOrderCard), findsNothing);
      expect(find.text('demo-order-a'), findsOneWidget);
      await _tap(tester, StatePreviewOrders, 'Go offline');
      expect(find.text('Offline with cached data'), findsOneWidget);
      expect(find.text('demo-order-a'), findsOneWidget);
      await _tap(tester, StatePreviewOrders, 'Deny access');
      expect(find.text('Access unavailable'), findsOneWidget);
      expect(find.text('demo-order-a'), findsNothing);
      await _tap(tester, StatePreviewOrders, 'Go offline');
      expect(find.text('Offline without cache'), findsOneWidget);
    },
  );

  testWidgets('latest refresh wins and late prior-account data stays hidden', (
    tester,
  ) async {
    await tester.pumpWidget(const StatePreviewApp());
    await tester.pumpAndSettle();
    await _tap(tester, StatePreviewOrders, 'Start two requests');
    await _tap(tester, StatePreviewOrders, 'Complete newest (updated)');
    expect(find.text('Completed'), findsOneWidget);
    await _tap(tester, StatePreviewOrders, 'Deliver oldest response');
    expect(find.text('Completed'), findsOneWidget);
    expect(find.text('In progress'), findsNothing);
    await _tap(tester, StatePreviewOrders, 'Start / refresh orders');
    await _tap(tester, StatePreviewOrders, 'Account B');
    expect(find.text('demo-order-a'), findsNothing);
    await _tap(tester, StatePreviewOrders, 'Deliver oldest response');
    expect(find.text('demo-order-a', skipOffstage: false), findsNothing);
    expect(find.text('Initial'), findsOneWidget);
    await _tap(tester, StatePreviewOrders, 'Complete success');
    expect(find.text('demo-order-b'), findsOneWidget);
    await _tap(tester, StatePreviewOrders, 'Sign out');
    expect(find.text('demo-order-b', skipOffstage: false), findsNothing);
    expect(find.text('Public services remain usable.'), findsOneWidget);
  });

  testWidgets(
    'quote, eligibility and slot changes preserve valid input and gate submit',
    (tester) async {
      await tester.pumpWidget(const StatePreviewApp());
      await tester.pumpAndSettle();
      await _tab(tester, 'Booking');
      expect(_submitEnabled(tester), isFalse);
      await _tap(tester, StatePreviewBooking, 'Load eligible offer');
      final edit = find.byType(EditableText);
      await tester.ensureVisible(edit);
      await tester.pumpAndSettle();
      await tester.enterText(edit, 'Synthetic note');
      tester.testTextInput.hide();
      await _selectSlot(tester);
      expect(_submitEnabled(tester), isTrue);
      await _tap(tester, StatePreviewBooking, 'Refresh quote');
      expect(find.text('MYR 135.00'), findsOneWidget);
      expect(tester.widget<TimeSlot>(find.byType(TimeSlot)).selected, isTrue);
      await _tap(tester, StatePreviewBooking, 'Expire selected slot');
      expect(
        tester.widget<TimeSlot>(find.byType(TimeSlot)).availability,
        BookingAvailability.unavailable,
      );
      expect(tester.widget<TimeSlot>(find.byType(TimeSlot)).selected, isFalse);
      expect(_submitEnabled(tester), isFalse);
      expect(find.text('Synthetic note'), findsOneWidget);
      expect(find.text('MYR 135.00'), findsOneWidget);
      await _tap(tester, StatePreviewBooking, 'Load eligible offer');
      await _selectSlot(tester);
      await _tap(tester, StatePreviewBooking, 'Ineligible offer');
      expect(_submitEnabled(tester), isFalse);
      await _tap(tester, StatePreviewBooking, 'Unknown offer response');
      expect(find.text('Unknown outcome'), findsOneWidget);
      expect(_submitEnabled(tester), isFalse);
      expect(find.text('Synthetic note'), findsOneWidget);
    },
  );

  testWidgets(
    'uncertain transaction blocks submission and reconciles to an existing booking',
    (tester) async {
      await tester.pumpWidget(const StatePreviewApp());
      await tester.pumpAndSettle();
      await _tab(tester, 'Booking');
      await _tap(tester, StatePreviewBooking, 'Load eligible offer');
      await _selectSlot(tester);
      await _tap(tester, StatePreviewBooking, 'Submit booking');
      expect(_submitEnabled(tester), isFalse);
      await _tap(tester, StatePreviewBooking, 'Return uncertain result');
      expect(find.text('Uncertain result'), findsOneWidget);
      expect(_submitEnabled(tester), isFalse);
      await _tap(tester, StatePreviewBooking, 'Check previous submission');
      expect(_submitEnabled(tester), isFalse);
      await _tap(tester, StatePreviewBooking, 'Return confirmed booking');
      expect(find.textContaining('demo-booking-a'), findsOneWidget);
      expect(_submitEnabled(tester), isFalse);
      await _tap(tester, StatePreviewBooking, 'Account B');
      expect(
        find.textContaining('demo-booking-a', skipOffstage: false),
        findsNothing,
      );
      expect(_submitEnabled(tester), isFalse);
    },
  );

  testWidgets(
    'blocked submission exposes disabled semantics and recovery is announced',
    (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(const StatePreviewApp());
      await tester.pumpAndSettle();
      await _tab(tester, 'Booking');
      await _tap(tester, StatePreviewBooking, 'Load eligible offer');
      await _selectSlot(tester);
      await _tap(tester, StatePreviewBooking, 'Submit booking');
      await _tap(tester, StatePreviewBooking, 'Return uncertain result');
      final button = _button(StatePreviewBooking, 'Submit booking');
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      final node = tester.getSemantics(
        find.descendant(of: button, matching: find.byType(TextButton)),
      );
      expect(
        node.getSemanticsData().flagsCollection.isEnabled,
        Tristate.isFalse,
      );
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
      final notice = find.bySemanticsLabel(
        'Uncertain result. Check the original attempt before another submission.',
      );
      await tester.ensureVisible(notice);
      await tester.pumpAndSettle();
      expect(
        tester
            .getSemantics(notice)
            .getSemanticsData()
            .flagsCollection
            .isLiveRegion,
        isTrue,
      );
      handle.dispose();
    },
  );

  testWidgets(
    'progress keeps latest event, rejects duplicates and different fulfilment',
    (tester) async {
      await tester.pumpWidget(const StatePreviewApp());
      await tester.pumpAndSettle();
      await _tab(tester, 'Progress');
      await _tap(tester, StatePreviewProgress, 'Deliver on the way');
      await _tap(tester, StatePreviewProgress, 'Deliver late assigned');
      expect(find.text('Historical event retained'), findsOneWidget);
      expect(
        tester
            .widget<BaterikuServiceProgress>(
              find.byType(BaterikuServiceProgress),
            )
            .currentIndex,
        2,
      );
      await _tap(tester, StatePreviewProgress, 'Repeat on the way');
      expect(find.text('Duplicate ignored'), findsOneWidget);
      expect(find.byType(BaterikuTimelineStep), findsNWidgets(2));
      await _tap(tester, StatePreviewProgress, 'Deliver different record');
      expect(find.text('Different record ignored'), findsOneWidget);
      await _tap(tester, StatePreviewProgress, 'Deliver conflicting version');
      expect(
        find.text('Conflicting version: refresh required'),
        findsOneWidget,
      );
      await _tap(tester, StatePreviewProgress, 'Deliver completed');
      expect(
        tester
            .widget<BaterikuServiceProgress>(
              find.byType(BaterikuServiceProgress),
            )
            .currentIndex,
        3,
      );
      await _tap(tester, StatePreviewProgress, 'Sign out');
      expect(
        find.byType(BaterikuServiceProgress, skipOffstage: false),
        findsNothing,
      );
    },
  );

  testWidgets(
    'internal preview can scroll on compact layouts with enlarged text and keyboard',
    (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(320, 640);
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(const StatePreviewApp());
      await tester.pumpAndSettle();
      await _tap(tester, StatePreviewOrders, 'Complete error');
      expect(tester.takeException(), isNull);
      await _tab(tester, 'Booking');
      await _tap(tester, StatePreviewBooking, 'Load eligible offer');
      tester.view.viewInsets = const FakeViewPadding(bottom: 200);
      await tester.pumpAndSettle();
      final note = find.byType(EditableText);
      await tester.ensureVisible(note);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      await _tab(tester, 'Progress');
      await _tap(tester, StatePreviewProgress, 'Deliver on the way');
      expect(tester.takeException(), isNull);
    },
  );
}
