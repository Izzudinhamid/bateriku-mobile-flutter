import 'dart:ui' show SemanticsAction, SemanticsRole, Tristate;

import 'package:bateriku_ui/design_system/theme/bateriku_theme.dart';
import 'package:bateriku_ui/design_system/tokens/bateriku_tokens.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_app_header.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_bottom_sheet.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_button.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_navigation.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_navigation_rows.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_stacked_footer.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_text_field.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget body) => MaterialApp(
  theme: BaterikuTheme.verifiedLight,
  home: Scaffold(body: body),
);

void main() {
  testWidgets(
    'header follows reference geometry and keeps actions reachable for long text',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 600);
      tester.view.padding = const FakeViewPadding(top: 24);
      addTearDown(tester.view.reset);
      int activations = 0;
      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topCenter,
            child: BaterikuAppHeader(
              title: 'Vehicle details',
              leading: BaterikuHeaderAction(
                kind: BaterikuHeaderActionKind.back,
                onPressed: () => activations++,
              ),
              trailing: const BaterikuHeaderAction(
                kind: BaterikuHeaderActionKind.cart,
                onPressed: null,
              ),
            ),
          ),
        ),
      );
      final header = find.byType(BaterikuAppHeader);
      final back = find.byType(BaterikuHeaderAction).first;
      expect(tester.getSize(header).height, 88);
      expect(tester.getSize(back), const Size(48, 48));
      expect(tester.getTopLeft(back).dx, 16);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      final button = tester
          .widgetList<TextButton>(find.byType(TextButton))
          .first;
      expect(
        button.style!.side!.resolve({WidgetState.focused})!.color,
        BaterikuSemanticColors.borderFocus,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(activations, 1);
      expect(
        tester
            .getSemantics(find.bySemanticsLabel('Cart'))
            .getSemanticsData()
            .hasAction(SemanticsAction.tap),
        isFalse,
      );

      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: const Align(
                alignment: Alignment.topCenter,
                child: BaterikuAppHeader(
                  layout: BaterikuHeaderLayout.sideTitle,
                  title: 'A very long header title should be readable at enlarged text',
                  leading: BaterikuHeaderAction(
                    kind: BaterikuHeaderActionKind.close,
                    onPressed: null,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(header).height, greaterThan(88));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'navigation maintains controlled selection, 14 px labels, and platform padding',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 600);
      tester.view.padding = const FakeViewPadding(bottom: 34);
      addTearDown(tester.view.reset);
      BaterikuDestination? selection = BaterikuDestination.home;
      int changes = 0;
      late StateSetter rebuild;
      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topCenter,
            child: StatefulBuilder(
              builder: (context, setState) {
                rebuild = setState;
                return BaterikuBottomNavigation(
                  selected: selection,
                  onSelected: (value) => setState(() {
                    selection = value;
                    changes++;
                  }),
                );
              },
            ),
          ),
        ),
      );
      final nav = find.byType(BaterikuBottomNavigation);
      expect(tester.getSize(nav).height, greaterThanOrEqualTo(106));
      expect(tester.takeException(), isNull);
      expect(tester.widget<Text>(find.text('Home')).style!.fontSize, 14);
      await tester.tap(find.text('Home'));
      expect(changes, 0);
      await tester.tap(find.text('Marketplace'));
      await tester.pumpAndSettle();
      expect(changes, 1);
      expect(selection, BaterikuDestination.marketplace);
      expect(
        tester
            .getSemantics(find.bySemanticsLabel('Marketplace'))
            .getSemanticsData()
            .flagsCollection
            .isSelected,
        Tristate.isTrue,
      );
      rebuild(() => selection = null);
      await tester.pumpAndSettle();
      expect(find.text('Marketplace'), findsNothing);
      expect(tester.getSize(nav).height, 34);
    },
  );

  testWidgets(
    'tabs support keyboard activation, Home treatment, and disabled semantics',
    (tester) async {
      int activated = 0;
      final focus = FocusNode();
      addTearDown(focus.dispose);
      await tester.pumpWidget(
        _app(
          Column(
            children: [
              BaterikuTab(
                label: 'Upcoming',
                selected: false,
                focusNode: focus,
                onSelected: () => activated++,
              ),
              BaterikuTab(
                label: 'Roadside',
                selected: true,
                variant: BaterikuTabVariant.home,
                onSelected: () {},
              ),
              const BaterikuTab(
                label: 'Unavailable',
                selected: true,
                onSelected: null,
              ),
            ],
          ),
        ),
      );
      focus.requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(activated, 1);
      final home = find.byType(BaterikuTab).at(1);
      expect(tester.getSize(home).height, 48);
      expect(tester.widget<Text>(find.text('Roadside')).style!.fontSize, 11);
      expect(
        tester.widget<Text>(find.text('Roadside')).style!.color,
        BaterikuSemanticColors.textPrimary,
      );
      final homeContainers = tester.widgetList<Container>(
        find.descendant(of: home, matching: find.byType(Container)),
      );
      expect(
        homeContainers.any(
          (w) =>
              w.decoration is BoxDecoration &&
              (w.decoration! as BoxDecoration).color ==
                  BaterikuLightColors.brandPrimary,
        ),
        isTrue,
      );
      final disabled = tester
          .getSemantics(find.bySemanticsLabel('Unavailable'))
          .getSemanticsData();
      expect(disabled.flagsCollection.isSelected, Tristate.isTrue);
      expect(disabled.hasAction(SemanticsAction.tap), isFalse);
      await tester.tap(find.text('Unavailable'));
      expect(activated, 1);
    },
  );

  testWidgets(
    'navigation rows expose caller actions and wrap compact details',
    (tester) async {
      var activations = 0;
      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 210,
              child: Column(
                children: [
                  BaterikuShortcutRow(
                    title: 'My Vouchers',
                    detail: 'View redeemed rewards and other offers',
                    onPressed: () => activations++,
                  ),
                  const BaterikuSettingsRow(
                    title: 'My Garage',
                    detail:
                        'A long vehicle description for the current service',
                    onPressed: null,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('My Vouchers'));
      expect(activations, 1);
      await tester.tap(find.text('My Garage'));
      expect(activations, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'sheet opens on its heading, changes extent, and restores the opener on Escape and Back',
    (tester) async {
      final opener = FocusNode();
      addTearDown(opener.dispose);
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => Column(
              children: [
                BaterikuButton(
                  label: 'Open',
                  focusNode: opener,
                  onPressed: () => BaterikuBottomSheet.show<void>(
                    context,
                    sheet: const BaterikuBottomSheet(
                      title: 'Check your battery',
                      summary: 'A short description',
                      illustration: Text('Artwork'),
                    ),
                    barrierColor: Colors.transparent,
                    opener: opener,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      final sheet = find.byType(BaterikuBottomSheet);
      Future<void> open() async {
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
      }

      await open();
      expect(tester.getSize(sheet).height, 400);
      final dialog = find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.role == SemanticsRole.dialog,
      );
      expect(
        tester.getSemantics(dialog).getSemanticsData().role,
        SemanticsRole.dialog,
      );
      final heading = find
          .ancestor(
            of: find.text('Check your battery'),
            matching: find.byType(Focus),
          )
          .first;
      expect(
        Focus.of(tester.element(find.text('Check your battery')))
            .hasPrimaryFocus,
        isTrue,
      );
      expect(tester.widget<Focus>(heading).skipTraversal, isTrue);
      expect(find.text('Artwork'), findsNothing);
      await tester.tap(find.bySemanticsLabel('Expand sheet'));
      await tester.pumpAndSettle();
      expect(tester.getSize(sheet).height, 560);
      expect(find.text('Artwork'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Expand sheet'));
      await tester.pumpAndSettle();
      expect(tester.getSize(sheet).height, 600);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      expect(opener.hasPrimaryFocus, isTrue);
      await open();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      expect(opener.hasPrimaryFocus, isTrue);
    },
  );

  testWidgets(
    'sheet Close, secondary and scrim dismiss, and the reused footer clears a compact IME',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 600);
      tester.view.padding = const FakeViewPadding(bottom: 34);
      tester.view.viewPadding = const FakeViewPadding(bottom: 34);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => BaterikuButton(
              label: 'Open',
              onPressed: () => BaterikuBottomSheet.show<void>(
                context,
                sheet: BaterikuBottomSheet(
                  title: 'Keyboard example',
                  summary: 'A long description. The footer can always be reached through scrolling.',
                  content: const BaterikuTextField(label: 'Notes'),
                  primary: BaterikuFooterAction(
                    label: 'Continue',
                    onPressed: () {},
                  ),
                  secondaryLabel: 'Maybe later',
                ),
                barrierColor: Colors.transparent,
              ),
            ),
          ),
        ),
      );
      Future<void> open() async {
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
      }

      Future<void> dismiss(Finder target) async {
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
        expect(find.byType(BaterikuBottomSheet), findsNothing);
      }

      await open();
      await dismiss(find.byType(BaterikuHeaderAction));
      await open();
      await tester.tapAt(const Offset(5, 100));
      await tester.pumpAndSettle();
      expect(find.byType(BaterikuBottomSheet), findsNothing);
      await open();
      final primary = find.widgetWithText(BaterikuButton, 'Continue');
      final secondary = find.widgetWithText(BaterikuButton, 'Maybe later');
      await tester.scrollUntilVisible(
        secondary,
        100,
        scrollable: find
            .descendant(
              of: find.byType(BaterikuBottomSheet),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.byType(BaterikuStackedFooter), findsOneWidget);
      await tester.ensureVisible(secondary);
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(secondary).dy - tester.getBottomLeft(primary).dy,
        16,
      );
      expect(tester.getBottomLeft(secondary).dy, lessThanOrEqualTo(600 - 34));
      tester.view.viewInsets = const FakeViewPadding(bottom: 250);
      tester.view.padding = const FakeViewPadding();
      await tester.pumpAndSettle();
      await tester.ensureVisible(primary);
      await tester.pumpAndSettle();
      expect(tester.getBottomLeft(primary).dy, lessThanOrEqualTo(350));
      await dismiss(secondary);
      expect(tester.takeException(), isNull);
    },
  );
}
