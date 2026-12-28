import 'package:bateriku_ui/design_system/theme/bateriku_theme.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_navigation.dart';
import 'package:bateriku_ui/features/home/home_discovery.dart';
import 'package:bateriku_ui/home_preview/customer_journey_preview.dart';
import 'package:bateriku_ui/home_preview/home_fixture.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _offers = [
  (
    partner: HomePartner.bHero,
    destination: Uri.https('example.test', '/bhero'),
  ),
  (
    partner: HomePartner.woksop,
    destination: Uri.https('example.test', '/woksop'),
  ),
];

Finder get _carousel => find.byType(HomePartnerCarousel);
Finder _card(HomePartner partner) => find.byKey(ValueKey(partner));
Finder get _horizontal => find.descendant(
  of: _carousel,
  matching: find.byWidgetPredicate(
    (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
  ),
);

void _viewport(WidgetTester tester, double width) {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _render(
  WidgetTester tester,
  ValueChanged<HomePartnerOffer> onPartner, {
  double scale = 1,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: BaterikuTheme.verifiedLight,
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: HomePartnerCarousel(offers: _offers, onPartner: onPartner),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'H01 carousel matches source card width, gap and next-card preview',
    (tester) async {
      _viewport(tester, 360);
      final opened = <HomePartner>[];
      await _render(tester, (offer) => opened.add(offer.partner));
      final first = tester.getRect(_card(HomePartner.woksop));
      final second = tester.getRect(_card(HomePartner.bHero));
      final viewport = tester.getRect(_carousel);
      expect(first.left, 16);
      expect(first.width, 312);
      // Flutter test uses Ahem rather than approved Inter. The source
      // 165px baseline can expand so wrapped glyphs remain readable.
      expect(first.height, greaterThanOrEqualTo(165));
      expect(second.size, first.size);
      expect(second.left - first.right, 12);
      expect(viewport.right - second.left, 20);
      expect(viewport.left, 0);
      expect(viewport.right, 360);
      expect(find.text('by Bateriku'), findsOneWidget);
      expect(find.text('Help driver get moving again'), findsOneWidget);

      await tester.drag(_carousel, const Offset(-205, 0));
      await tester.pumpAndSettle();
      final position = tester.state<ScrollableState>(_horizontal).position;
      expect(position.pixels, closeTo(position.maxScrollExtent, 0.5));
      expect(tester.getRect(_card(HomePartner.bHero)).right, closeTo(344, 0.5));
      expect(opened, isEmpty);
      await tester.tap(find.text('Register as BHero →'));
      await tester.pumpAndSettle();
      expect(opened, [HomePartner.bHero]);
      await tester.drag(_carousel, const Offset(230, 0));
      await tester.pumpAndSettle();
      expect(position.pixels, closeTo(0, 0.5));
      expect(tester.getRect(_card(HomePartner.woksop)).left, closeTo(16, 0.5));
    },
  );

  testWidgets(
    'compact enlarged text grows both cards equally without overflow',
    (tester) async {
      _viewport(tester, 320);
      await _render(tester, (_) {}, scale: 2);
      final first = tester.getRect(_card(HomePartner.woksop));
      final second = tester.getRect(_card(HomePartner.bHero));
      expect(first.width, 272);
      expect(first.height, greaterThan(165));
      expect(second.size, first.size);
      expect(tester.takeException(), isNull);
      await tester.drag(_carousel, const Offset(-245, 0));
      await tester.pumpAndSettle();
      expect(find.text('Register as BHero →').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'integrated Home retains carousel snap and vertical position across root tabs',
    (tester) async {
      _viewport(tester, 360);
      await tester.pumpWidget(
        const CustomerJourneyPreviewApp(scenario: HomePreviewScenario.partners),
      );
      await tester.pumpAndSettle();
      final vertical = find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first;
      await tester.scrollUntilVisible(_carousel, 300, scrollable: vertical);
      await tester.ensureVisible(_carousel);
      await tester.pumpAndSettle();
      expect(find.byType(HomeDiscoverySection), findsNothing);
      final homeScroll = tester.state<ScrollableState>(vertical).position;
      final previousY = homeScroll.pixels;
      await tester.drag(_carousel, const Offset(-240, 0));
      await tester.pumpAndSettle();
      final previousX = tester
          .state<ScrollableState>(_horizontal)
          .position
          .pixels;
      expect(previousX, greaterThan(0));
      expect(homeScroll.pixels, closeTo(previousY, 0.5));
      final explore = find.text('Explore Marketplace');
      await tester.ensureVisible(explore);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(_carousel).bottom,
        lessThan(tester.getRect(explore).top),
      );
      final homeY = homeScroll.pixels;
      final nav = find.byType(BaterikuBottomNavigation);
      await tester.tap(
        find.descendant(of: nav, matching: find.text('Account')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: nav, matching: find.text('Home')));
      await tester.pumpAndSettle();
      expect(homeScroll.pixels, closeTo(homeY, 0.5));
      expect(
        tester.state<ScrollableState>(_horizontal).position.pixels,
        closeTo(previousX, 0.5),
      );
      expect(tester.takeException(), isNull);
    },
  );
}
