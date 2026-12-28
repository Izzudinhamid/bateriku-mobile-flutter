import 'package:bateriku_ui/app/navigation/app_navigation_controller.dart';
import 'package:bateriku_ui/app/navigation/app_route.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_button.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_navigation.dart';
import 'package:bateriku_ui/navigation_preview/navigation_fixtures.dart';
import 'package:bateriku_ui/navigation_preview/navigation_preview_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Finder _action(String label) => find.byKey(ValueKey('preview-action-$label'));

Future<void> _tap(WidgetTester tester, String label) async {
  final target = _action(label);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _systemBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

void main() {
  late AppNavigationController controller;

  setUp(() {
    controller = NavigationFixtures.createController();
  });

  tearDown(() => controller.dispose());

  testWidgets(
    'Home entries preserve category and the originating button focus',
    (tester) async {
      await tester.pumpWidget(NavigationPreviewApp(controller: controller));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Essential'));
      await tester.pumpAndSettle();
      await _tap(tester, 'Explore Marketplace');
      expect(find.text('Marketplace fixture'), findsOneWidget);
      expect(controller.current.route, const AppRoute.marketplace());
      await _tap(tester, 'Return to origin');
      expect(controller.homeContext.category, HomeCategory.essential);
      expect(
        tester
            .widget<BaterikuButton>(_action('Explore Marketplace'))
            .focusNode!
            .hasFocus,
        isTrue,
      );

      await tester.tap(find.text('Marketplace'));
      await tester.pumpAndSettle();
      expect(controller.current.route, const AppRoute.marketplace());
      await _systemBack(tester);
      expect(controller.current.route, const AppRoute.home());
      expect(controller.entries, hasLength(1));
      expect(controller.homeContext.category, HomeCategory.essential);
    },
  );

  testWidgets(
    'sign-in cancel and success preserve source and permitted draft context',
    (tester) async {
      await tester.pumpWidget(NavigationPreviewApp(controller: controller));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Car Services'));
      await tester.pumpAndSettle();
      await _tap(tester, 'Use demo vehicle');
      await _tap(tester, 'Start Battery Purchase');
      expect(find.text('Sign-in fixture'), findsOneWidget);
      await _tap(tester, 'Cancel sign-in');
      expect(controller.current.route, const AppRoute.home());
      expect(controller.homeContext.category, HomeCategory.carServices);
      expect(
        tester
            .widget<BaterikuButton>(_action('Start Battery Purchase'))
            .focusNode!
            .hasFocus,
        isTrue,
      );

      await _tap(tester, 'Start Battery Purchase');
      await _tap(tester, 'Sign in as demo account A');
      expect(find.text('Demo draft: demo-draft'), findsOneWidget);
      expect(find.text('Demo vehicle: demo-vehicle'), findsOneWidget);
      await _tap(tester, 'Open demo receipt');
      final receipt = controller.current.id;
      await _tap(tester, 'Track from receipt');
      expect(find.text('Fulfilment: roadsideBattery'), findsOneWidget);
      await _systemBack(tester);
      expect(controller.current.id, receipt);
      expect(
        tester
            .widget<BaterikuButton>(_action('Track from receipt'))
            .focusNode!
            .hasFocus,
        isTrue,
      );
    },
  );

  testWidgets(
    'history selects the correct fulfilment and restores list scroll and focus',
    (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(320, 230);
      addTearDown(tester.view.reset);
      controller.replaceSession(NavigationFixtures.accountOne);
      await tester.pumpWidget(NavigationPreviewApp(controller: controller));
      await tester.pumpAndSettle();

      await _tap(tester, 'Open Account');
      await _tap(tester, 'Orders & bookings');
      final target = _action('Battery service · Workshop');
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      final scrollable = Scrollable.of(tester.element(target));
      final oldPosition = scrollable.position.pixels;
      final origin = controller.current.id;

      await tester.tap(target);
      await tester.pumpAndSettle();
      expect(find.text('Record ID: demo-record-01'), findsOneWidget);
      expect(find.text('Fulfilment: workshopBooking'), findsOneWidget);
      await _systemBack(tester);
      expect(controller.current.id, origin);
      expect(Scrollable.of(tester.element(target)), same(scrollable));
      expect(scrollable.position.pixels, oldPosition);
      expect(tester.widget<BaterikuButton>(target).focusNode!.hasFocus, isTrue);
    },
  );

  testWidgets(
    'phone notifications resume only after successful access and recovery is generic',
    (tester) async {
      await tester.pumpWidget(NavigationPreviewApp(controller: controller));
      await tester.pumpAndSettle();
      await _tap(tester, 'Simulate phone notification');
      await _tap(tester, 'Sign in as demo account B');
      expect(find.text('Destination unavailable'), findsOneWidget);
      expect(find.textContaining('demo-record-01'), findsNothing);
      expect(find.textContaining('roadsideBattery'), findsNothing);
      expect(controller.current.route.record, isNull);
      await tester.tap(find.text('Return to origin'));
      await tester.pumpAndSettle();
      expect(controller.current.route, const AppRoute.home());
      expect(
        tester
            .widget<BaterikuButton>(_action('Simulate phone notification'))
            .focusNode!
            .hasFocus,
        isTrue,
      );

      controller.replaceSession(NavigationFixtures.accountOne);
      await tester.pumpAndSettle();
      await _tap(tester, 'Simulate phone notification');
      expect(find.text('Record ID: demo-record-01'), findsOneWidget);
      await _systemBack(tester);
      expect(controller.current.route, const AppRoute.home());
      await _tap(tester, 'Simulate invalid phone link');
      expect(find.text('Destination unavailable'), findsOneWidget);
      expect(find.textContaining('demo-record-01'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('account replacement removes the previous private page subtree', (
    tester,
  ) async {
    controller.replaceSession(NavigationFixtures.accountOne);
    await tester.pumpWidget(NavigationPreviewApp(controller: controller));
    await tester.pumpAndSettle();
    await _tap(tester, 'Track from Home');
    expect(find.text('Record ID: demo-record-01'), findsOneWidget);
    controller.replaceSession(NavigationFixtures.accountTwo);
    await tester.pump();
    expect(
      find.text('Record ID: demo-record-01', skipOffstage: false),
      findsNothing,
    );
    expect(find.text('Navigation QA'), findsOneWidget);
    await tester.pumpAndSettle();
  });
  testWidgets(
    'standalone Navigation Preview uses the same stationary primary shell',
    (tester) async {
      await tester.pumpWidget(NavigationPreviewApp(controller: controller));
      await tester.pumpAndSettle();
      final bar = find.byType(BaterikuBottomNavigation);
      final element = tester.element(bar);
      final bounds = tester.getRect(bar);
      Finder tab(String label) =>
          find.descendant(of: bar, matching: find.text(label));
      await tester.tap(tab('Marketplace'));
      await tester.pump();
      expect(find.text('Marketplace fixture'), findsOneWidget);
      expect(tester.element(bar), same(element));
      expect(tester.getRect(bar), bounds);
      expect(
        tester.widget<BaterikuBottomNavigation>(bar).selected,
        BaterikuDestination.marketplace,
      );
      await tester.tap(tab('My Garage'));
      await tester.pumpAndSettle();
      expect(find.text('Sign-in fixture'), findsOneWidget);
      expect(controller.pendingDestination, const AppRoute.garage());
      await _tap(tester, 'Sign in as demo account A');
      expect(find.text('My Garage fixture'), findsOneWidget);
      expect(
        tester.widget<BaterikuBottomNavigation>(bar).selected,
        BaterikuDestination.vehicle,
      );
      expect(tester.element(bar), same(element));
      await tester.tap(tab('Home'));
      await tester.pump();
      expect(find.text('Navigation QA'), findsOneWidget);
      expect(tester.element(bar), same(element));
      expect(tester.getRect(bar), bounds);
    },
  );
}
