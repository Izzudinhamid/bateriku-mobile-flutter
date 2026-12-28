import 'package:bateriku_ui/design_system/widgets/bateriku_app_header.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_bottom_sheet.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_navigation.dart';
import 'package:bateriku_ui/widget_gallery/widget_gallery_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';

void main() {
  testWidgets('Side title shows enabled Close and keeps a disabled example', (
    tester,
  ) async {
    await tester.pumpWidget(
      const WidgetGalleryApp(initialSection: GallerySection.navigation),
    );
    await tester.pumpAndSettle();
    final sideTitle = find.byWidgetPredicate(
      (widget) =>
          widget is BaterikuAppHeader &&
          widget.layout == BaterikuHeaderLayout.sideTitle,
    );
    final close = find.descendant(
      of: sideTitle,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is BaterikuHeaderAction &&
            widget.kind == BaterikuHeaderActionKind.close,
      ),
    );
    await tester.ensureVisible(close);
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(find.text('Close action preview'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    final disabledClose = find.byWidgetPredicate(
      (widget) =>
          widget is BaterikuHeaderAction &&
          widget.kind == BaterikuHeaderActionKind.close &&
          widget.onPressed == null,
    );
    await tester.ensureVisible(disabledClose);
    expect(disabledClose.hitTestable(), findsOneWidget);
    await tester.tap(disabledClose);
    await tester.pumpAndSettle();
    expect(find.text('Close action preview'), findsNothing);
  });

  testWidgets(
    'Navigation opens directly and Back preserves the selected destination',
    (tester) async {
      await tester.pumpWidget(
        const WidgetGalleryApp(initialSection: GallerySection.navigation),
      );
      await tester.pumpAndSettle();
      expect(find.text('Vehicle details'), findsOneWidget);
      final marketplace = find.text('Marketplace');
      await tester.ensureVisible(marketplace);
      await tester.pumpAndSettle();
      await tester.tap(marketplace);
      await tester.pumpAndSettle();
      final open = find.text('Open selected destination');
      await tester.ensureVisible(open);
      await tester.pumpAndSettle();
      await tester.tap(open);
      await tester.pumpAndSettle();
      expect(find.text('Marketplace preview'), findsOneWidget);
      await tester.tap(find.byType(BaterikuHeaderAction).hitTestable());
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<BaterikuBottomNavigation>(
              find.byType(BaterikuBottomNavigation),
            )
            .selected,
        BaterikuDestination.marketplace,
      );
      final homeTab = find.text('Car Services');
      await tester.ensureVisible(homeTab);
      await tester.pumpAndSettle();
      await tester.tap(homeTab);
      await tester.pumpAndSettle();
      final openService = find.text('Open selected service tab');
      await tester.ensureVisible(openService);
      await tester.pumpAndSettle();
      await tester.tap(openService);
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      final tab = find.ancestor(
        of: homeTab,
        matching: find.byType(BaterikuTab),
      );
      expect(tester.widget<BaterikuTab>(tab).selected, isTrue);
    },
  );

  testWidgets('Sheets opens directly with keyboard and scrolling fixture', (
    tester,
  ) async {
    await tester.pumpWidget(
      const WidgetGalleryApp(initialSection: GallerySection.sheets),
    );
    await tester.pumpAndSettle();
    final trigger = find.text('Open keyboard and scrolling example');
    await tester.tap(trigger);
    await tester.pumpAndSettle();
    expect(find.byType(BaterikuBottomSheet), findsOneWidget);
    expect(find.text('Vehicle notes'), findsOneWidget);
    final input = find.byType(EditableText);
    await tester.ensureVisible(input);
    await tester.enterText(input, 'Sample notes');
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(input).focusNode.hasFocus, isTrue);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Sheet dismissed'), findsOneWidget);
  });
}
