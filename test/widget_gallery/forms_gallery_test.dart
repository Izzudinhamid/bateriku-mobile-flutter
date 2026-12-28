import 'package:bateriku_ui/design_system/widgets/bateriku_stacked_footer.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_text_field.dart';
import 'package:bateriku_ui/widget_gallery/widget_gallery_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Forms can open directly for visual QA', (tester) async {
    await tester.pumpWidget(const WidgetGalleryApp(openForms: true));
    await tester.pumpAndSettle();
    expect(find.text('BaterikuTextField'), findsOneWidget);
    expect(find.text('Mock onboarding'), findsOneWidget);
    expect(find.text('Mock booking'), findsOneWidget);
  });

  testWidgets('Forms shows the selected and disabled radio state', (
    tester,
  ) async {
    await tester.pumpWidget(const WidgetGalleryApp(openForms: true));
    final row = find.text('Email · Selected and disabled');
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    expect(row.hitTestable(), findsOneWidget);
    expect(find.text('Selected · Unavailable'), findsOneWidget);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.text('Selected · Unavailable'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'booking fixture reuses the footer and recovers inline at 2× with an IME',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 600);
      tester.view.viewPadding = const FakeViewPadding(bottom: 34);
      tester.view.padding = const FakeViewPadding(bottom: 34);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(const WidgetGalleryApp(openForms: true));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mock booking'));
      await tester.pumpAndSettle();
      final footer = find.byType(BaterikuStackedFooter);
      final submit = find.descendant(
        of: footer,
        matching: find.text('Continue'),
      );
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text('Enter a phone number to continue.'), findsOneWidget);
      expect(find.text('Select a vehicle to continue.'), findsOneWidget);
      expect(find.text('Ahmad Firdaus'), findsOneWidget);

      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      tester.view.padding = const FakeViewPadding();
      final phone = find.byWidgetPredicate(
        (widget) =>
            widget is BaterikuTextField && widget.label == 'Phone number',
      );
      final editable = find.descendant(
        of: phone,
        matching: find.byType(EditableText),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(editable);
      await tester.pumpAndSettle();
      await tester.enterText(editable, '5550123');
      await tester.pumpAndSettle();
      expect(find.text('Enter a phone number to continue.'), findsNothing);
      expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      expect(tester.getBottomRight(submit).dy, lessThanOrEqualTo(340));
      expect(tester.takeException(), isNull);
    },
  );
}
