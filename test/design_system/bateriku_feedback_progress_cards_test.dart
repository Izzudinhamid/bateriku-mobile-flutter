import 'package:bateriku_ui/design_system/assets/bateriku_assets.dart';
import 'package:bateriku_ui/design_system/theme/bateriku_theme.dart';
import 'package:bateriku_ui/design_system/tokens/bateriku_tokens.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_cards.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_feedback.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_feedback_state.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_progress.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget child) => MaterialApp(
  theme: BaterikuTheme.verifiedLight,
  home: Scaffold(
    body: Center(child: SizedBox(width: 328, child: child)),
  ),
);

Finder _serviceTileWell(Finder icon) => find.ancestor(
  of: icon,
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is Container &&
        widget.constraints ==
            const BoxConstraints.tightFor(
              width: BaterikuComponentSizes.serviceTileIconWell,
              height: BaterikuComponentSizes.serviceTileIconWell,
            ),
  ),
);

void main() {
  testWidgets('notice tones keep their Figma paint and readable semantics', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    for (final (kind, surface) in [
      (BaterikuNoticeKind.info, BaterikuFeedbackColors.infoNoticeFill),
      (BaterikuNoticeKind.warning, BaterikuLightColors.statusWarningSurface),
      (BaterikuNoticeKind.error, BaterikuFeedbackColors.errorNoticeFill),
      (BaterikuNoticeKind.success, BaterikuFeedbackColors.successNoticeFill),
      (BaterikuNoticeKind.neutral, BaterikuSemanticColors.surfaceSoft),
    ]) {
      await tester.pumpWidget(
        _host(
          BaterikuNotice(
            kind: kind,
            title: 'Booking',
            message: 'Check details',
            liveRegion: true,
          ),
        ),
      );
      expect(find.bySemanticsLabel('Booking. Check details'), findsOneWidget);
      final painted =
          tester
                  .widget<DecoratedBox>(
                    find
                        .descendant(
                          of: find.byType(BaterikuNotice),
                          matching: find.byType(DecoratedBox),
                        )
                        .first,
                  )
                  .decoration
              as BoxDecoration;
      expect(painted.color, surface);
      expect(painted.borderRadius, BorderRadius.circular(12));
    }
    handle.dispose();
  });

  testWidgets('loading and disabled feedback block the primary action', (
    tester,
  ) async {
    var primary = 0;
    var secondary = 0;
    await tester.pumpWidget(
      _host(
        BaterikuFeedbackState(
          variant: BaterikuFeedbackVariant.loading,
          title: 'Loading products',
          message: 'Waiting for data',
          actionLabel: 'Submit',
          onAction: () => primary++,
        ),
      ),
    );
    expect(find.text('Submit'), findsNothing);
    await tester.pumpWidget(
      _host(
        BaterikuFeedbackState(
          variant: BaterikuFeedbackVariant.disabledAction,
          title: 'Unavailable',
          message: 'This product is out of stock',
          statusLabel: 'Out of stock',
          actionLabel: 'Add to cart',
          onAction: () => primary++,
          alternativeLabel: 'Browse products',
          onAlternative: () => secondary++,
        ),
      ),
    );
    await tester.tap(find.text('Add to cart'));
    await tester.tap(find.text('Browse products'));
    expect(primary, 0);
    expect(secondary, 1);
  });

  testWidgets('progress labels report the supplied state and step', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(
        const Column(
          children: [
            BaterikuStepIndicator(currentStep: 3),
            BaterikuTimelineStep(
              status: BaterikuTimelineStatus.issue,
              title: 'Delivery delayed',
              detail: '09:10',
            ),
            BaterikuServiceProgress(
              milestones: ['Confirmed', 'Assigned', 'On the way', 'Complete'],
              currentIndex: 2,
            ),
          ],
        ),
      ),
    );
    expect(find.text('Step 3 of 5'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Delivery delayed. Issue · 09:10'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Current status: On the way. Step 3 of 4'),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets(
    'Service Tile uses 44 px at rest and 28 px while pressed or focused',
    (tester) async {
      final focus = FocusNode();
      addTearDown(focus.dispose);
      var count = 0;
      const glyph = ValueKey('glyph');
      Widget build(VoidCallback? action) => _host(
        BaterikuServiceTile(
          label: 'Car Services',
          icon: SvgPicture.asset(BaterikuAssets.wrenchIcon, key: glyph),
          focusNode: focus,
          onOpen: action,
        ),
      );
      await tester.pumpWidget(build(() => count++));
      final target = find.byKey(glyph);
      Finder frame(double extent) => find.ancestor(
        of: target,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is SizedBox &&
              widget.width == extent &&
              widget.height == extent,
        ),
      );
      final well = _serviceTileWell(target);
      final label = find.text('Car Services');
      void expectCentered(double extent) {
        expect(frame(extent), findsOneWidget);
        expect(tester.getSize(target), const Size(24, 24));
        expect(tester.getCenter(target), tester.getCenter(well));
        expect(tester.getCenter(label).dx, tester.getCenter(well).dx);
        expect(tester.getTopLeft(label).dy - tester.getBottomLeft(well).dy, 8);
      }

      expectCentered(44);
      final grab = await tester.startGesture(tester.getCenter(target));
      await tester.pump();
      expectCentered(28);
      await grab.up();
      await tester.pump();
      expect(count, 1);
      expectCentered(28);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(count, 2);
      await tester.pumpWidget(build(null));
      await tester.tap(find.text('Car Services'));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(count, 2);
      expectCentered(28);
    },
  );

  testWidgets('Service Tile centers other registered service SVGs', (
    tester,
  ) async {
    for (final asset in [BaterikuAssets.carIcon, BaterikuAssets.batteryIcon]) {
      await tester.pumpWidget(
        _host(
          BaterikuServiceTile(
            label: 'Service',
            icon: SvgPicture.asset(asset),
            onOpen: () {},
          ),
        ),
      );
      final icon = find.byType(SvgPicture);
      final well = _serviceTileWell(icon);
      expect(tester.getCenter(icon), tester.getCenter(well));
      expect(tester.getSize(icon), const Size(24, 24));
    }
  });

  testWidgets('Order card provides one keyboard and pointer action', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final focus = FocusNode();
    addTearDown(focus.dispose);
    var calls = 0;
    await tester.pumpWidget(
      _host(
        BaterikuOrderCard(
          category: 'Service',
          reference: 'BTK-A',
          status: BaterikuStatusKind.info,
          statusLabel: 'Order received',
          item: 'Battery service',
          amount: 'RM90',
          metadata: '5 November',
          onOpen: () => calls++,
          focusNode: focus,
          image: Image.asset(BaterikuAssets.galleryAmaronPhoto),
        ),
      ),
    );
    expect(
      find.bySemanticsLabel(
        'Service. BTK-A. Order received. Battery service. 5 November. RM90. View details',
      ),
      findsOneWidget,
    );
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(calls, 1);
    await tester.tap(find.text('View details →'));
    expect(calls, 2);
    expect(
      tester.widget<Text>(find.text('5 November')).style!.color,
      BaterikuLightColors.neutral600,
    );
    handle.dispose();
  });
}
