import 'package:bateriku_ui/design_system/tokens/bateriku_tokens.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_button.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_stacked_footer.dart';
import 'package:bateriku_ui/widget_gallery/footer_gallery.dart';
import 'package:bateriku_ui/widget_gallery/widget_gallery_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> openFooter(WidgetTester tester) async {
    await tester.pumpWidget(const WidgetGalleryApp());
    final tab = find.widgetWithText(Tab, 'Footer');
    await tester.ensureVisible(tab);
    await tester.pumpAndSettle();
    await tester.tap(tab);
    await tester.pumpAndSettle();
  }

  testWidgets('footer fixture switches layout and drives real button states', (
    tester,
  ) async {
    await openFooter(tester);
    expect(find.byType(BaterikuStackedFooter), findsOneWidget);
    expect(find.widgetWithText(BaterikuButton, 'Cancel'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Primary only'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(BaterikuButton, 'Cancel'), findsNothing);

    await tester.tap(find.widgetWithText(BaterikuButton, 'Continue'));
    await tester.pump();
    expect(find.text('Activations: 1 · Continue'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('Primary disabled')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(BaterikuButton, 'Continue'));
    await tester.pump();
    expect(find.text('Activations: 1 · Continue'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('Primary loading')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(BaterikuButton, 'Loading…'));
    await tester.pump();
    expect(find.text('Activations: 1 · Continue'), findsOneWidget);
  });

  testWidgets(
    'keyboard preview uses the approved color without changing primary',
    (tester) async {
      await openFooter(tester);
      final field = find.byType(TextField);
      final label = find.text('Keyboard preview');
      await tester.ensureVisible(field);
      await tester.enterText(field, 'QA preview');
      await tester.pumpAndSettle();

      const color = BaterikuSemanticColors.surfaceAssistance;
      final theme = Theme.of(tester.element(field));
      final editable = tester.widget<EditableText>(
        find.descendant(of: field, matching: find.byType(EditableText)),
      );
      final decorator = tester.widget<InputDecorator>(
        find.descendant(of: field, matching: find.byType(InputDecorator)),
      );
      expect(decorator.isFocused, isTrue);
      expect(DefaultTextStyle.of(tester.element(label)).style.color, color);
      expect(
        decorator.decoration.focusedBorder,
        const UnderlineInputBorder(
          borderSide: BorderSide(color: color, width: BaterikuStroke.stroke2),
        ),
      );
      expect(editable.style, theme.textTheme.bodyLarge!.copyWith(color: color));
      expect(editable.cursorColor, color);
      expect(editable.controller.text, 'QA preview');
      expect(tester.testTextInput.isVisible, isTrue);
      expect(theme.colorScheme.primary, BaterikuLightColors.brandPrimary);
    },
  );

  testWidgets(
    'scrollable content switch uses the approved thumbs in both states',
    (tester) async {
      await openFooter(tester);
      final toggle = find.widgetWithText(SwitchListTile, 'Scrollable content');
      final switchFinder = find.descendant(
        of: toggle,
        matching: find.byType(Switch),
      );

      final inactive = tester.widget<Switch>(switchFinder);
      expect(inactive.value, isFalse);
      expect(
        inactive.thumbColor!.resolve({}),
        BaterikuSemanticColors.surfaceAssistance,
      );

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      final active = tester.widget<Switch>(switchFinder);
      expect(active.value, isTrue);
      expect(
        active.thumbColor!.resolve({WidgetState.selected}),
        BaterikuLightColors.surfaceBase,
      );
    },
  );

  testWidgets(
    'scrollable footer fixture clears IME at a small viewport and 2× text',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 600);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetViewInsets);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await openFooter(tester);
      final scrollable = find
          .descendant(
            of: find.byType(FooterGallery),
            matching: find.byType(Scrollable),
          )
          .first;
      final longContent = find.widgetWithText(
        SwitchListTile,
        'Scrollable content',
      );
      await tester.scrollUntilVisible(longContent, 100, scrollable: scrollable);
      await tester.tap(longContent);
      await tester.pumpAndSettle();
      final field = find.byType(TextField);
      await tester.scrollUntilVisible(field, 100, scrollable: scrollable);
      await tester.showKeyboard(field);
      tester.view.viewInsets = const FakeViewPadding(bottom: 230);
      await tester.pumpAndSettle();

      final secondary = find.widgetWithText(BaterikuButton, 'Cancel');
      await tester.scrollUntilVisible(secondary, 80, scrollable: scrollable);
      await tester.pumpAndSettle();
      final primaryBounds = tester.getRect(
        find.widgetWithText(BaterikuButton, 'Continue'),
      );
      final secondaryBounds = tester.getRect(secondary);
      expect(primaryBounds.height, greaterThan(52));
      expect(secondaryBounds.top - primaryBounds.bottom, 16);
      expect(secondaryBounds.bottom, lessThan(600 - 230));
      expect(tester.testTextInput.isVisible, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('gallery uses the shared button in an interactive fixture', (
    tester,
  ) async {
    await tester.pumpWidget(const WidgetGalleryApp());
    expect(find.text('Bateriku Widget Gallery'), findsOneWidget);
    final example = find.widgetWithText(BaterikuButton, 'Try button');

    await tester.tap(example);
    await tester.pump();
    expect(find.text('Activations: 1'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Disabled'));
    await tester.pump();
    await tester.tap(example);
    await tester.pump();
    expect(find.text('Activations: 1'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Loading'));
    await tester.pump();
    final loading = find.widgetWithText(BaterikuButton, 'Loading…');
    await tester.tap(loading.first);
    await tester.pump();
    expect(find.text('Activations: 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
