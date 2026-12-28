import 'dart:math' as math;
import 'dart:ui' show SemanticsAction, Tristate;

import 'package:bateriku_ui/design_system/theme/bateriku_theme.dart';
import 'package:bateriku_ui/design_system/tokens/bateriku_tokens.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_button.dart';
import 'package:flutter/gestures.dart' show kPressTimeout;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

enum _State { enabled, pressed, focused, loading, disabled }

const _surface = BaterikuLightColors.surfaceBase;
const _soft = BaterikuSemanticColors.surfaceSoft;
const _brand = BaterikuLightColors.brandPrimary;
const _clear = Colors.transparent;

const _fills = {
  ButtonVariant.primary: [
    _brand,
    BaterikuLightButtonColors.primaryPressed,
    _brand,
    _brand,
    BaterikuLightButtonColors.primaryDisabled,
  ],
  ButtonVariant.secondary: [_surface, _soft, _surface, _surface, _soft],
  ButtonVariant.ghost: [_clear, _soft, _clear, _clear, _soft],
  ButtonVariant.tertiary: [_surface, _soft, _surface, _surface, _soft],
};

Widget _host(Widget button, {double width = 358, double scale = 1}) =>
    MaterialApp(
      theme: BaterikuTheme.verifiedLight,
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: Scaffold(
            body: Center(
              child: SingleChildScrollView(
                child: SizedBox(width: width, child: button),
              ),
            ),
          ),
        ),
      ),
    );

Material _surfaceOf(WidgetTester tester) => tester.widget<Material>(
  find
      .descendant(of: find.byType(TextButton), matching: find.byType(Material))
      .first,
);

void main() {
  test(
    'the approved active Primary label passes the normal-text contrast check',
    () {
      double contrast(Color a, Color b) {
        final first = a.computeLuminance();
        final second = b.computeLuminance();
        return (math.max(first, second) + 0.05) /
            (math.min(first, second) + 0.05);
      }

      const label = BaterikuSemanticColors.textPrimary;
      expect(contrast(label, _brand), greaterThanOrEqualTo(4.5));
      expect(
        contrast(label, BaterikuLightButtonColors.primaryPressed),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contrast(BaterikuSemanticColors.borderFocus, _brand),
        greaterThanOrEqualTo(3),
      );
    },
  );

  for (final variant in ButtonVariant.values) {
    for (final state in _State.values) {
      testWidgets('${variant.name} ${state.name} matches approved style', (
        tester,
      ) async {
        final states = WidgetStatesController(switch (state) {
          _State.pressed => {WidgetState.pressed},
          _State.focused => {WidgetState.focused},
          _ => {},
        });
        addTearDown(states.dispose);
        await tester.pumpWidget(
          _host(
            BaterikuButton(
              label: 'Continue',
              variant: variant,
              isLoading: state == _State.loading,
              onPressed: state == _State.disabled ? null : () {},
              statesController: states,
            ),
          ),
        );

        final material = _surfaceOf(tester);
        final style = material.textStyle!;
        final shape = material.shape! as RoundedRectangleBorder;
        final outlined =
            variant == ButtonVariant.secondary ||
            variant == ButtonVariant.tertiary;
        final button = tester.getRect(find.byType(TextButton));
        expect(button.size, const Size(358, 52));
        expect(material.color, _fills[variant]![state.index]);
        expect(
          shape.borderRadius,
          const BorderRadius.all(Radius.circular(BaterikuRadius.radius12)),
        );
        expect(shape.side, switch (state) {
          _State.focused => const BorderSide(
            color: BaterikuSemanticColors.borderFocus,
            width: BaterikuStroke.stroke2,
          ),
          _ when outlined => const BorderSide(
            color: BaterikuSemanticColors.borderControl,
            width: BaterikuStroke.stroke1,
          ),
          _ => BorderSide.none,
        });
        expect(
          style.color,
          state == _State.disabled
              ? BaterikuSemanticColors.textSecondary
              : BaterikuSemanticColors.textPrimary,
        );
        expect(style.fontFamily, 'Inter');
        expect(style.fontSize, 16);
        expect(style.height, closeTo(20 / 16, 0.000001));
        expect(style.letterSpacing, 0);
        expect(
          style.fontWeight,
          variant == ButtonVariant.ghost && state == _State.pressed
              ? FontWeight.w400
              : FontWeight.w600,
        );
        final label = find.text(
          state == _State.loading ? 'Loading…' : 'Continue',
        );
        expect(label, findsOneWidget);
        final labelBounds = tester.getRect(label);
        final padding = tester
            .widget<TextButton>(find.byType(TextButton))
            .style!
            .padding!;
        expect(
          padding.resolve(states.value),
          const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        );
        expect(labelBounds.top, greaterThanOrEqualTo(button.top + 16));
        expect(labelBounds.bottom, lessThanOrEqualTo(button.bottom - 16));
        final hasArrow =
            (variant == ButtonVariant.ghost ||
                variant == ButtonVariant.tertiary) &&
            state != _State.disabled &&
            state != _State.loading;
        expect(find.text('→'), hasArrow ? findsOneWidget : findsNothing);
        if (hasArrow) {
          final arrowFinder = find.text('→');
          final arrow = tester.widget<Text>(arrowFinder);
          final arrowBounds = tester.getRect(arrowFinder);
          expect(
            arrow.style,
            BaterikuTypography.labelAction.toTextStyle(
              color: BaterikuLightColors.textOnBrand,
            ),
          );
          if (variant == ButtonVariant.tertiary) {
            final contentStart = button.left + BaterikuSpace.space24;
            final labelEnd = arrowBounds.left - BaterikuSpace.space8;
            expect(
              arrowBounds.right,
              closeTo(button.right - BaterikuSpace.space24, 0.01),
            );
            expect(
              labelBounds.center.dx,
              closeTo((contentStart + labelEnd) / 2, 0.01),
            );
          } else {
            expect(
              (labelBounds.left + arrowBounds.right) / 2,
              closeTo(button.center.dx, 0.01),
            );
          }
        } else {
          expect(labelBounds.center.dx, closeTo(button.center.dx, 0.01));
        }
      });
    }
  }

  testWidgets(
    'touch and keyboard drive pressed, focused, and activation states',
    (tester) async {
      final focus = FocusNode();
      addTearDown(focus.dispose);
      var activations = 0;
      await tester.pumpWidget(
        _host(
          BaterikuButton(
            label: 'Continue',
            focusNode: focus,
            onPressed: () => activations++,
          ),
        ),
      );
      focus.requestFocus();
      await tester.pump();
      expect(
        (_surfaceOf(tester).shape! as RoundedRectangleBorder).side.width,
        2,
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(TextButton)),
      );
      await tester.pump(kPressTimeout);
      expect(
        _surfaceOf(tester).color,
        BaterikuLightButtonColors.primaryPressed,
      );
      await gesture.up();
      await tester.pump();
      expect(activations, 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(activations, 2);
    },
  );

  testWidgets(
    'disabled and busy buttons block touch, keyboard, and semantic activation',
    (tester) async {
      final handle = tester.ensureSemantics();
      final focus = FocusNode();
      addTearDown(focus.dispose);
      var activations = 0;

      Future<void> show({required bool enabled, bool loading = false}) =>
          tester.pumpWidget(
            _host(
              BaterikuButton(
                label: 'Confirm booking',
                variant: ButtonVariant.tertiary,
                focusNode: focus,
                isLoading: loading,
                onPressed: enabled ? () => activations++ : null,
              ),
            ),
          );

      final button = find.byType(TextButton);
      await show(enabled: true);
      focus.requestFocus();
      await tester.pump();
      final available = tester.getSemantics(button);
      expect(available.label, 'Confirm booking');
      expect(
        available.getSemanticsData().hasAction(SemanticsAction.tap),
        isTrue,
      );
      available.owner!.performAction(available.id, SemanticsAction.tap);
      expect(activations, 1);

      for (final loading in [false, true]) {
        await show(enabled: loading, loading: loading);
        focus.requestFocus();
        await tester.pump();
        final node = tester.getSemantics(button);
        final data = node.getSemanticsData();
        expect(data.flagsCollection.isButton, isTrue);
        expect(data.flagsCollection.isEnabled, Tristate.isFalse);
        expect(data.flagsCollection.isLiveRegion, loading);
        expect(
          node.label,
          loading ? 'Confirm booking, Loading…' : 'Confirm booking',
        );
        expect(data.hasAction(SemanticsAction.tap), isFalse);
        expect(focus.hasFocus, isFalse);
        node.owner!.performAction(node.id, SemanticsAction.tap);
        await tester.tap(button);
        await tester.tap(button);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        expect(activations, 1);
      }

      await show(enabled: true);
      await tester.tap(button);
      expect(activations, 2);
      handle.dispose();
    },
  );

  testWidgets('loading remains inactive when a pending gesture completes', (
    tester,
  ) async {
    var activations = 0;
    Widget button({bool loading = false}) => _host(
      BaterikuButton(
        label: 'Continue',
        isLoading: loading,
        onPressed: () => activations++,
      ),
    );
    await tester.pumpWidget(button());
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(TextButton)),
    );
    await tester.pump(kPressTimeout);
    await tester.pumpWidget(button(loading: true));
    await gesture.up();
    await tester.pump();
    expect(activations, 0);
  });

  testWidgets('Tertiary hugs its content when there is no parent width limit', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        UnconstrainedBox(
          child: BaterikuButton(
            label: 'Continue',
            variant: ButtonVariant.tertiary,
            onPressed: () {},
          ),
        ),
      ),
    );
    final button = tester.getRect(find.byType(TextButton));
    final label = tester.getRect(find.text('Continue'));
    final arrow = tester.getRect(find.text('→'));
    expect(arrow.left - label.right, closeTo(BaterikuSpace.space8, 0.01));
    expect(arrow.right, closeTo(button.right - BaterikuSpace.space24, 0.01));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Ghost trailing action remains legible and interactive at 2x', (
    tester,
  ) async {
    var activations = 0;
    await tester.pumpWidget(
      _host(
        BaterikuButton(
          label: 'Sign out',
          variant: ButtonVariant.ghost,
          alignArrowToEnd: true,
          onPressed: () => activations++,
        ),
        width: 160,
        scale: 2,
      ),
    );
    final button = tester.getRect(find.byType(TextButton));
    final label = tester.getRect(find.text('Sign out'));
    final arrow = tester.getRect(find.text('→'));
    expect(
      button.height,
      greaterThan(BaterikuComponentSizes.buttonBaselineHeight),
    );
    expect(
      label.left,
      greaterThanOrEqualTo(button.left + BaterikuSpace.space24),
    );
    expect(arrow.right, closeTo(button.right - BaterikuSpace.space24, 0.01));
    expect(arrow.center.dy, closeTo(label.center.dy, 0.01));
    await tester.tap(find.byType(TextButton));
    await tester.pumpAndSettle();
    expect(activations, 1);
    expect(tester.takeException(), isNull);
  });

  for (final variant in ButtonVariant.values) {
    testWidgets(
      '${variant.name} keeps a long label legible at 2x in a compact layout',
      (tester) async {
        tester.view.physicalSize = const Size(320, 480);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        const label = 'Continue with another vehicle';
        await tester.pumpWidget(
          _host(
            BaterikuButton(label: label, variant: variant, onPressed: () {}),
            width: 160,
            scale: 2,
          ),
        );
        final button = tester.getRect(find.byType(TextButton));
        final text = tester.getRect(find.text(label));
        expect(button.width, 160);
        expect(
          button.height,
          greaterThan(BaterikuComponentSizes.buttonBaselineHeight),
        );
        expect(text.left, greaterThanOrEqualTo(button.left + 24));
        expect(text.right, lessThanOrEqualTo(button.right - 24));
        expect(text.top, greaterThanOrEqualTo(button.top + 16));
        expect(text.bottom, lessThanOrEqualTo(button.bottom - 16));
        if (variant == ButtonVariant.ghost ||
            variant == ButtonVariant.tertiary) {
          final arrow = tester.getRect(find.text('→'));
          expect(arrow.left - text.right, closeTo(BaterikuSpace.space8, 0.01));
          expect(arrow.right, lessThanOrEqualTo(button.right - 24));
          expect(arrow.center.dy, closeTo(text.center.dy, 0.01));
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
}
