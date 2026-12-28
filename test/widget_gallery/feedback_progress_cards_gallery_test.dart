import 'package:bateriku_ui/design_system/widgets/bateriku_cards.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_feedback_state.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_progress.dart';
import 'package:bateriku_ui/widget_gallery/feedback_progress_fixture.dart';
import 'package:bateriku_ui/widget_gallery/widget_gallery_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _gallery = WidgetGalleryApp(
  initialSection: GallerySection.feedbackProgressCards,
);

Future<void> _tap(WidgetTester tester, String label) async {
  final target = find.text(label);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  test('repeated, late and foreign events preserve authoritative progress', () {
    final feed = DemoTrackingFeed(orderId: 'demo-001');
    expect(feed.record(demoProgressEvents[0]), DemoEventResult.applied);
    expect(feed.record(demoProgressEvents[2]), DemoEventResult.applied);
    expect(feed.record(demoProgressEvents[1]), DemoEventResult.historical);
    expect(feed.record(demoProgressEvents[1]), DemoEventResult.repeated);
    expect(
      feed.record((
        orderId: 'demo-002',
        eventId: 'complete',
        sequence: 40,
        milestone: 3,
        time: '09:40',
      )),
      DemoEventResult.differentOrder,
    );
    expect(feed.current, demoProgressEvents[2]);
    expect(feed.events, demoProgressEvents.take(3).toList());
  });

  testWidgets('retry remains loading until an explicit response arrives', (
    tester,
  ) async {
    await tester.pumpWidget(_gallery);
    await tester.pumpAndSettle();
    await _tap(tester, 'Retry');
    expect(find.text('Loading products'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('Products loaded'), findsNothing);
    await _tap(tester, 'Deliver mock response');
    expect(find.text('Products loaded'), findsOneWidget);
    await _tap(tester, 'Reset retry example');
    expect(find.text('Couldn’t load products'), findsOneWidget);
  });

  testWidgets(
    'Gallery replays events and preserves the current step through Back',
    (tester) async {
      await tester.pumpWidget(_gallery);
      await tester.pumpAndSettle();
      await _tap(tester, 'Progress');
      await _tap(tester, 'Next step');
      expect(find.text('Step 2 of 5'), findsOneWidget);
      await _tap(tester, 'Previous step');
      expect(find.text('Step 1 of 5'), findsOneWidget);
      await _tap(tester, 'Deliver new event');
      await _tap(tester, 'Deliver late event');
      expect(find.text('Late event added to history'), findsOneWidget);
      await _tap(tester, 'Repeat latest event');
      expect(find.text('Repeated event ignored'), findsOneWidget);
      expect(
        tester
            .widget<BaterikuServiceProgress>(
              find.byType(BaterikuServiceProgress),
            )
            .currentIndex,
        2,
      );
    },
  );

  testWidgets(
    'mixed order list opens exact record and returns to the same scroll position',
    (tester) async {
      await tester.pumpWidget(_gallery);
      await tester.pumpAndSettle();
      await _tap(tester, 'Cards');
      final second = find.widgetWithText(BaterikuOrderCard, 'Order #BTK102482');
      final reference = find.text('Order #BTK102482');
      await tester.ensureVisible(reference);
      await tester.pumpAndSettle();
      final scrollable = Scrollable.of(tester.element(second));
      final oldPosition = scrollable.position.pixels;
      await tester.tap(reference);
      await tester.pumpAndSettle();
      expect(find.text('Selected record demo-002'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Returned from BTK102482'), findsOneWidget);
      expect(Scrollable.of(tester.element(second)), same(scrollable));
      expect(scrollable.position.pixels, oldPosition);
      expect(
        tester.widget<BaterikuOrderCard>(second).focusNode!.hasFocus,
        isTrue,
      );
    },
  );

  testWidgets(
    'compact layout and text scaling stay independent across all previews',
    (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(390, 810);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_gallery);
      await tester.pumpAndSettle();

      final preview = find.byKey(const ValueKey('ui09-preview'));
      var scaleLabel = '1.0x';
      double readScale() =>
          MediaQuery.textScalerOf(tester.element(preview)).scale(20) / 20;
      final fullWidth = tester.getSize(preview).width;
      await _tap(tester, 'Compact layout');
      expect(tester.getSize(preview).width, 320);
      expect(readScale(), 1);
      for (final (label, scale) in [
        ('1.25x', 1.25),
        ('1.5x', 1.5),
        ('2.0x', 2.0),
      ]) {
        await _tap(tester, scaleLabel);
        await _tap(tester, label);
        expect(readScale(), scale);
        scaleLabel = label;
      }
      for (final section in ['Progress', 'Cards']) {
        await _tap(tester, section);
        expect(tester.getSize(preview).width, 320);
        expect(readScale(), 2);
        expect(tester.takeException(), isNull);
      }
      await _tap(tester, 'Reset preview settings');
      expect(tester.getSize(preview).width, fullWidth);
      expect(readScale(), 1);
      expect(find.byType(BaterikuFeedbackState), findsNothing);
    },
  );
}
