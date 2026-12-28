import 'dart:ui' show ImageByteFormat, SemanticsAction, Tristate;

import 'package:bateriku_ui/design_system/theme/bateriku_theme.dart';
import 'package:bateriku_ui/design_system/tokens/bateriku_tokens.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_button.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_stacked_footer.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void _noop() {}

const _primary = BaterikuFooterAction(label: 'Continue', onPressed: _noop);
const _secondary = BaterikuFooterAction(label: 'Cancel', onPressed: _noop);

Widget _host(
  BaterikuStackedFooter footer, {
  double width = 360,
  bool resize = true,
}) => MaterialApp(
  theme: BaterikuTheme.verifiedLight,
  home: Scaffold(
    resizeToAvoidBottomInset: resize,
    body: Align(
      alignment: Alignment.bottomCenter,
      child: SizedBox(width: width, child: footer),
    ),
  ),
);

Finder _button(String label) => find.widgetWithText(BaterikuButton, label);

void main() {
  testWidgets('stacked actions use the revised gap and retain their geometry', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const BaterikuStackedFooter(primary: _primary, secondary: _secondary),
      ),
    );
    final footer = tester.getRect(find.byType(BaterikuStackedFooter));
    final primary = tester.getRect(_button('Continue'));
    final secondary = tester.getRect(_button('Cancel'));

    expect(footer.size, const Size(360, 148));
    expect(primary.size, const Size(328, 52));
    expect(secondary.size, primary.size);
    expect(primary.left - footer.left, 16);
    expect(footer.right - primary.right, 16);
    expect(primary.top - footer.top, 12);
    expect(secondary.top - primary.bottom, 16);
    expect(footer.bottom - secondary.bottom, 16);
    expect(secondary.left, primary.left);
    expect(
      tester.widget<BaterikuButton>(_button('Continue')).variant,
      ButtonVariant.primary,
    );
    expect(
      tester.widget<BaterikuButton>(_button('Cancel')).variant,
      ButtonVariant.secondary,
    );
  });

  testWidgets('Primary-only reflows to available width without a second slot', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(const BaterikuStackedFooter(primary: _primary), width: 300),
    );

    expect(find.byType(BaterikuButton), findsOneWidget);
    expect(tester.getSize(_button('Continue')), const Size(268, 52));
    expect(
      tester.getSize(find.byType(BaterikuStackedFooter)),
      const Size(300, 80),
    );
  });

  testWidgets('the parent shows through the footer and its bottom safe area', (
    tester,
  ) async {
    const background = BaterikuSemanticColors.surfaceSoft;
    const insets = FakeViewPadding(bottom: 34);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 480);
    tester.view.padding = insets;
    tester.view.viewPadding = insets;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);

    final boundaryKey = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: BaterikuTheme.verifiedLight,
        home: Scaffold(
          body: RepaintBoundary(
            key: boundaryKey,
            child: const ColoredBox(
              color: background,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: BaterikuStackedFooter(
                  primary: _primary,
                  secondary: _secondary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final footer = tester.getRect(find.byType(BaterikuStackedFooter));
    final primary = tester.getRect(_button('Continue'));
    final secondary = tester.getRect(_button('Cancel'));
    expect(footer.bottom - secondary.bottom, 50);

    await tester.runAsync(() async {
      final boundary =
          boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      final image = await boundary.toImage();
      try {
        final pixels = (await image.toByteData(
          format: ImageByteFormat.rawRgba,
        ))!;
        int pixel(int x, int y) => pixels.getUint32((image.width * y + x) * 4);
        int rgba(Color color) {
          final argb = color.toARGB32();
          return ((argb & 0xFFFFFF) << 8) | (argb >>> 24);
        }

        final backgroundPixel = rgba(background);
        for (final row in [
          footer.top.toInt(),
          (primary.bottom + secondary.top) ~/ 2,
          footer.bottom.toInt() - 1,
        ]) {
          expect(
            Iterable.generate(image.width, (x) => pixel(x, row)),
            everyElement(backgroundPixel),
            reason: 'parent background at row $row',
          );
        }
        expect(
          pixel(32, primary.center.dy.toInt()),
          rgba(BaterikuLightColors.brandPrimary),
        );
        expect(
          pixel(32, secondary.center.dy.toInt()),
          rgba(BaterikuLightColors.surfaceBase),
        );
      } finally {
        image.dispose();
      }
    });
  });

  testWidgets('platform safe areas sit outside the fixed action padding', (
    tester,
  ) async {
    const insets = FakeViewPadding(left: 20, right: 10, bottom: 34);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = insets;
    tester.view.viewPadding = insets;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);

    await tester.pumpWidget(
      _host(const BaterikuStackedFooter(primary: _primary)),
    );
    final footer = tester.getRect(find.byType(BaterikuStackedFooter));
    final action = tester.getRect(_button('Continue'));

    expect(action.left - footer.left, 36);
    expect(footer.right - action.right, 26);
    expect(footer.bottom - action.bottom, 50);
  });

  testWidgets('actions clear the keyboard whether or not the host resizes', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 620);
    tester.view.viewPadding = const FakeViewPadding(bottom: 34);
    tester.view.viewInsets = const FakeViewPadding(bottom: 250);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.view.resetViewInsets);

    const footer = BaterikuStackedFooter(
      primary: _primary,
      secondary: _secondary,
    );
    await tester.pumpWidget(_host(footer, resize: false));
    final withoutResize = tester.getRect(_button('Cancel'));
    expect(withoutResize.bottom, 620 - 250 - 16);

    await tester.pumpWidget(_host(footer));
    expect(tester.getRect(_button('Cancel')), withoutResize);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keyboard traversal activates Primary before Secondary', (
    tester,
  ) async {
    final activated = <String>[];
    await tester.pumpWidget(
      _host(
        BaterikuStackedFooter(
          primary: BaterikuFooterAction(
            label: 'Continue',
            onPressed: () => activated.add('Primary'),
          ),
          secondary: BaterikuFooterAction(
            label: 'Cancel',
            onPressed: () => activated.add('Secondary'),
          ),
        ),
      ),
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(activated, ['Primary']);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(activated, ['Primary', 'Secondary']);

    await tester.tap(_button('Cancel'));
    expect(activated, ['Primary', 'Secondary', 'Secondary']);
  });

  testWidgets('each action exposes and enforces its own unavailable state', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      var activations = 0;
      await tester.pumpWidget(
        _host(
          BaterikuStackedFooter(
            primary: const BaterikuFooterAction(
              label: 'Continue',
              onPressed: null,
            ),
            secondary: BaterikuFooterAction(
              label: 'Cancel',
              onPressed: () => activations++,
              isLoading: true,
              loadingLabel: 'Cancelling…',
              loadingAnnouncement: 'Cancelling booking',
            ),
          ),
        ),
      );

      final disabled = find.widgetWithText(TextButton, 'Continue');
      final loading = find.widgetWithText(TextButton, 'Cancelling…');
      for (final button in [disabled, loading]) {
        final node = tester.getSemantics(button);
        final data = node.getSemanticsData();
        expect(data.flagsCollection.isEnabled, Tristate.isFalse);
        expect(data.hasAction(SemanticsAction.tap), isFalse);
        node.owner!.performAction(node.id, SemanticsAction.tap);
        await tester.tap(button);
      }
      final busy = tester.getSemantics(loading).getSemanticsData();
      expect(busy.label, 'Cancelling booking');
      expect(busy.flagsCollection.isLiveRegion, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(activations, 0);
    } finally {
      semantics.dispose();
    }
  });
}
