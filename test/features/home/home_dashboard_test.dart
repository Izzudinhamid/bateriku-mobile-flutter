import 'dart:async';

import 'package:bateriku_ui/app/navigation/app_navigation_controller.dart';
import 'package:bateriku_ui/app/navigation/app_route.dart';
import 'package:bateriku_ui/app/state/confirmed_session.dart';
import 'package:bateriku_ui/app/state/screen_data.dart';
import 'package:bateriku_ui/design_system/tokens/bateriku_tokens.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_button.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_navigation.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_app_header.dart';
import 'package:bateriku_ui/features/home/state/home_events.dart';
import 'package:bateriku_ui/features/home/home_service_grid.dart';
import 'package:bateriku_ui/features/home/state/home_dashboard_controller.dart';
import 'package:bateriku_ui/home_preview/customer_journey_preview.dart';
import 'package:bateriku_ui/home_preview/home_fixture.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_otp_preview.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_permission_fixture.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_phone_preview.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_profile_fixture.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

Finder button(String label) => find.byWidgetPredicate(
  (widget) => widget is BaterikuButton && widget.label == label,
);

Future<void> tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> openHome(WidgetTester tester, HomePreviewScenario scenario) async {
  await tester.pumpWidget(CustomerJourneyPreviewApp(scenario: scenario));
  await tester.pumpAndSettle();
}

void main() {
  test(
    'all fifteen approved service artworks load from the asset bundle',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      for (final service in HomeService.values) {
        final bytes = await rootBundle.load(service.artwork);
        expect(bytes.lengthInBytes, greaterThan(100));
      }
      expect(
        HomeService.values
            .where((s) => s.category == HomeCategory.roadside)
            .length,
        6,
      );
      expect(
        HomeService.values
            .where((s) => s.category == HomeCategory.carServices)
            .length,
        6,
      );
      expect(
        HomeService.values
            .where((s) => s.category == HomeCategory.essential)
            .length,
        3,
      );
    },
  );

  test(
    'selected vehicle and new location never rewrite an existing booking',
    () async {
      final fixture = HomeFixture(HomePreviewScenario.multiple);
      final session = ConfirmedSession(accountId: fixture.initialAccount);
      final navigation = AppNavigationController(
        initialAccountId: session.accountId,
        accessPolicy: (_) => RouteAccess.public,
        resolveRecord: fixture.resolveRecord,
      );
      final controller = HomeDashboardController(
        session: session,
        navigation: navigation,
        loadVehicles: fixture.loadVehicles,
        loadBookings: fixture.loadBookings,
        loadUnread: fixture.loadUnread,
      );
      addTearDown(() {
        controller.dispose();
        navigation.dispose();
        session.dispose();
        fixture.dispose();
      });
      await controller.load();
      expect(controller.vehicle, HomeFixture.vehicleA);
      expect(controller.featuredBooking, HomeFixture.bookingA);
      expect(controller.activeBookings.length, 2);
      controller.selectVehicle(HomeFixture.vehicleB.id);
      controller.setLocation(
        OnboardingPermissionFixture.sampleLocation,
        sessionVersion: session.version,
      );
      expect(controller.vehicle, HomeFixture.vehicleB);
      expect(controller.featuredBooking!.vehicleId, HomeFixture.vehicleA.id);
      expect(
        controller.featuredBooking!.location,
        HomeFixture.bookingA.location,
      );
      controller.selectVehicle('unknown-vehicle');
      expect(controller.vehicle, HomeFixture.vehicleB);
      await controller.retryVehicles();
      expect(controller.vehicle, HomeFixture.vehicleB);
    },
  );

  test('session replacement clears private data and rejects pending reads and location', () async {
    final fixture = HomeFixture(HomePreviewScenario.multiple);
    final session = ConfirmedSession(accountId: fixture.initialAccount);
    final navigation = AppNavigationController(
      initialAccountId: session.accountId,
      accessPolicy: (_) => RouteAccess.public,
      resolveRecord: fixture.resolveRecord,
    );
    final pending = Completer<ReadOutcome<HomeVehicles>>();
    final controller = HomeDashboardController(
      session: session,
      navigation: navigation,
      loadVehicles: (_, _) => pending.future,
      loadBookings: fixture.loadBookings,
      loadUnread: fixture.loadUnread,
    );
    addTearDown(() {
      controller.dispose();
      navigation.dispose();
      session.dispose();
      fixture.dispose();
    });
    controller.selectCategory(HomeCategory.essential);
    final load = controller.load();
    await Future<void>.delayed(Duration.zero);
    final oldVersion = session.version;
    session.replace(null);
    navigation.replaceSession(null);
    pending.complete(
      const ReadValue((
        vehicles: [HomeFixture.vehicleA],
        defaultId: 'fixture-honda',
      )),
    );
    await load;
    controller.setLocation(
      OnboardingPermissionFixture.sampleLocation,
      sessionVersion: oldVersion,
    );
    expect(controller.vehicle, isNull);
    expect(controller.activeBookings, isEmpty);
    expect(controller.location, isNull);
    expect(controller.hasUnread, isFalse);
    expect(controller.category, HomeCategory.essential);
    expect(navigation.homeContext.vehicleId, isNull);
  });

  for (final (scenario, expected) in [
    (HomePreviewScenario.guest, 'Your vehicle'),
    (HomePreviewScenario.noVehicle, 'No vehicle added'),
    (HomePreviewScenario.returning, HomeFixture.vehicleA.title),
    (HomePreviewScenario.activeBooking, 'Active roadside request'),
    (HomePreviewScenario.offlineCached, 'Cached details · refresh to track'),
    (HomePreviewScenario.offlineNoCache, 'Your vehicle · Offline'),
    (HomePreviewScenario.partial, 'Your vehicle couldn’t load'),
  ]) {
    testWidgets(
      'Home renders ${scenario.name} with public service categories',
      (tester) async {
        await openHome(tester, scenario);
        if (scenario == HomePreviewScenario.offlineCached) {
          await tester.scrollUntilVisible(find.text(expected), 120);
        }
        expect(find.text(expected), findsOneWidget);
        expect(find.text('Call Bateriku'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('partial failure retries only its section', (tester) async {
    await openHome(tester, HomePreviewScenario.partial);
    await tap(tester, button('Retry Your vehicle'));
    expect(find.text(HomeFixture.vehicleA.title), findsOneWidget);
    expect(find.text('Your vehicle couldn’t load'), findsNothing);
    expect(find.text('Active roadside request'), findsOneWidget);
  });

  testWidgets('Home tabs and both Marketplace entries preserve category', (
    tester,
  ) async {
    await openHome(tester, HomePreviewScenario.guest);
    await tester.scrollUntilVisible(find.text('Car Services'), 150);
    await tap(tester, find.text('Car Services'));
    expect(find.text('Periodical Service'), findsOneWidget);
    await tap(tester, find.text('Marketplace'));
    expect(find.text('Development fixture destination'), findsOneWidget);
    await tap(tester, button('Back to Home'));
    expect(find.text('Periodical Service'), findsOneWidget);
    await tester.scrollUntilVisible(button('Explore Marketplace'), 150);
    await tap(tester, button('Explore Marketplace'));
    expect(find.text('Development fixture destination'), findsOneWidget);
    await tap(tester, button('Back to Home'));
    await tester.scrollUntilVisible(find.text('Essential'), -100);
    await tap(tester, find.text('Essential'));
    expect(find.text('Parking'), findsOneWidget);
    await tap(tester, find.text('Parking'));
    expect(find.text('Coming Soon'), findsOneWidget);
    await tap(tester, button('Go back'));
    expect(find.text('Parking'), findsOneWidget);
  });

  testWidgets('exact booking selected from multiple bookings', (tester) async {
    await openHome(tester, HomePreviewScenario.multiple);
    await tester.scrollUntilVisible(button('View all (2)'), 150);
    await tap(tester, button('View all (2)'));
    expect(button('Track booking'), findsNWidgets(2));
    await tap(tester, button('Track booking').first);
    expect(find.text('Workshop booking · fixture-workshop-02'), findsOneWidget);
    await tap(
      tester,
      find.byWidgetPredicate(
        (w) =>
            w is BaterikuHeaderAction &&
            w.kind == BaterikuHeaderActionKind.back,
      ),
    );
    expect(find.text('Active roadside request'), findsOneWidget);
  });

  testWidgets('expired session returns to guest without private information', (
    tester,
  ) async {
    await openHome(tester, HomePreviewScenario.expired);
    expect(find.text('Sign in again'), findsOneWidget);
    await tap(tester, button('Continue as guest'));
    expect(find.text('Your vehicle'), findsOneWidget);
    expect(find.text(HomeFixture.vehicleA.title), findsNothing);
  });

  testWidgets(
    'Welcome to Home through phone, OTP, profile and optional permissions',
    (tester) async {
      await openHome(tester, HomePreviewScenario.welcome);
      await tap(tester, button('Create an account'));
      await tester.enterText(
        find.byType(TextField),
        OnboardingPhoneFixture.sampleNumber,
      );
      await tester.pumpAndSettle();
      await tap(tester, button('Continue'));
      await tester.enterText(
        find.byKey(const ValueKey('onboarding-otp-editor')),
        OnboardingOtpFixture.sampleCode,
      );
      await tester.pumpAndSettle();
      expect(find.text('Let’s complete your profile'), findsOneWidget);
      await tester.enterText(
        find.descendant(
          of: find.byKey(const ValueKey('profile-name')),
          matching: find.byType(TextField),
        ),
        OnboardingProfileFixture.sampleName,
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const ValueKey('profile-email')),
          matching: find.byType(TextField),
        ),
        OnboardingProfileFixture.sampleEmail,
      );
      await tester.pumpAndSettle();
      await tap(tester, button('Continue'));
      await tap(tester, button('Check location permission'));
      await tap(tester, button('Choose location manually'));
      await tap(tester, button('Use this location'));
      await tap(tester, button('Check notification permission'));
      expect(find.text('Push disabled'), findsOneWidget);
      await tester.scrollUntilVisible(button('Continue'), 150);
      await tap(tester, button('Continue'));
      await tap(tester, button('Continue to Home'));
      expect(find.text('No vehicle added'), findsOneWidget);
      expect(find.textContaining('Shah Alam, Selangor'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'guest gate cancels and returning sign-in resumes exact vehicle intent',
    (tester) async {
      await openHome(tester, HomePreviewScenario.guest);
      await tap(tester, find.text('Add your vehicle  →'));
      expect(find.text('Sign in to save your vehicle'), findsOneWidget);
      await tap(tester, button('Not now'));
      expect(find.text('Your vehicle'), findsOneWidget);
      await tap(tester, find.text('Add your vehicle  →'));
      await tap(tester, button('Sign in'));
      await tester.enterText(
        find.byType(TextField),
        OnboardingPhoneFixture.sampleNumber,
      );
      await tester.pumpAndSettle();
      await tap(tester, button('Continue'));
      await tester.enterText(
        find.byKey(const ValueKey('onboarding-otp-editor')),
        OnboardingOtpFixture.sampleCode,
      );
      await tester.pumpAndSettle();
      expect(find.text('Add a vehicle'), findsOneWidget);
      await tap(tester, button('Cancel'));
      expect(find.text(HomeFixture.vehicleA.title), findsOneWidget);
    },
  );

  testWidgets('Home manual location recovery uses actual permission screens', (
    tester,
  ) async {
    await openHome(tester, HomePreviewScenario.activeBooking);
    await tap(tester, find.textContaining('Service location'));
    await tap(tester, button('Choose location manually'));
    await tap(tester, button('Use this location'));
    expect(find.textContaining('Shah Alam, Selangor'), findsOneWidget);
    expect(find.text('Active roadside request'), findsOneWidget);
  });

  testWidgets(
    'compact Home with 2x text keeps urgent action and categories reachable',
    (tester) async {
      tester.view.physicalSize = const Size(320, 680);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await openHome(tester, HomePreviewScenario.multiple);
      expect(tester.takeException(), isNull);
      expect(
        tester.getBottomRight(button('Call Bateriku')).dy,
        lessThan(tester.getTopLeft(find.byType(BaterikuBottomNavigation)).dy),
      );
      await tester.scrollUntilVisible(find.text('Car Services'), 150);
      await tap(tester, find.text('Car Services'));
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(find.text('Periodical Service'), 100);
      expect(find.text('Periodical Service'), findsOneWidget);
    },
  );
  testWidgets(
    'HOME-04 searches approved address fixtures and passes exact new-service location',
    (tester) async {
      await openHome(tester, HomePreviewScenario.activeBooking);
      await tap(tester, find.textContaining('Service location'));
      await tap(tester, button('Choose location manually'));
      await tester.enterText(find.byType(TextField), 'nonexistent');
      await tester.pumpAndSettle();
      expect(find.text('No matching locations'), findsOneWidget);
      expect(
        tester.widget<BaterikuButton>(button('Use this location')).onPressed,
        isNull,
      );
      await tester.enterText(find.byType(TextField), 'Renai Jelutong');
      await tester.pumpAndSettle();
      await tap(tester, find.text('Renai Jelutong Residences'));
      await tap(tester, button('Use this location'));
      expect(
        find.textContaining('Service location  ·  Renai Jelutong Residences'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(find.text('Battery Purchase'), 150);
      await tap(tester, find.text('Battery Purchase'));
      expect(
        find.text('New-service location: Renai Jelutong Residences'),
        findsOneWidget,
      );
      await tap(tester, button('Back to Home'));
      expect(find.text('Active roadside request'), findsOneWidget);
    },
  );

  testWidgets(
    'HOME-04 outside coverage recovers to Roadside without changing existing booking',
    (tester) async {
      await openHome(tester, HomePreviewScenario.activeBooking);
      await tap(tester, find.textContaining('Service location'));
      await tap(tester, button('Choose location manually'));
      await tester.enterText(find.byType(TextField), 'Johor Bahru');
      await tester.pumpAndSettle();
      await tap(tester, find.text('Renaissance Johor Bahru Hotel'));
      await tap(tester, button('Use this location'));
      expect(find.text('No BGarage near this location'), findsOneWidget);
      await tap(tester, button('View Roadside assistance'));
      expect(find.text('Active roadside request'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Car Services'), 150);
      await tap(tester, find.text('Car Services'));
      await tester.scrollUntilVisible(find.text('Periodical Service'), 80);
      await tap(tester, find.text('Periodical Service'));
      expect(find.text('No BGarage near this location'), findsOneWidget);
      await tap(tester, button('Change location'));
      await tester.enterText(find.byType(TextField), 'Renai Jelutong');
      await tester.pumpAndSettle();
      await tap(tester, find.text('Renai Jelutong Residences'));
      await tap(tester, button('Use this location'));
      expect(find.text('No BGarage near this location'), findsNothing);
    },
  );

  testWidgets('Home lookup failure presents specified retry and manual path', (
    tester,
  ) async {
    await openHome(tester, HomePreviewScenario.lookupFailed);
    await tap(tester, find.textContaining('Service location'));
    expect(find.text('We couldn’t find your location'), findsOneWidget);
    await tap(tester, button('Try again'));
    expect(find.text('We couldn’t find your location'), findsOneWidget);
    await tap(tester, button('Enter an address'));
    await tap(tester, button('Use this location'));
    expect(find.textContaining('Service location'), findsOneWidget);
  });

  testWidgets(
    'Granted and Settings-return fixture outcomes resolve current service location',
    (tester) async {
      await openHome(tester, HomePreviewScenario.locationGranted);
      await tap(tester, find.textContaining('Service location'));
      expect(find.textContaining('Shah Alam, Selangor'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await openHome(tester, HomePreviewScenario.settingsGranted);
      await tap(tester, find.textContaining('Service location'));
      await tap(tester, button('Settings'));
      await tap(tester, button('Allow location'));
      expect(find.textContaining('Service location'), findsOneWidget);
    },
  );

  testWidgets(
    'HOME-08 initial loading resolves while public content stays available',
    (tester) async {
      await tester.pumpWidget(
        const CustomerJourneyPreviewApp(scenario: HomePreviewScenario.loading),
      );
      await tester.pump();
      expect(find.text('Loading your vehicle…'), findsOneWidget);
      expect(button('Call Bateriku'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text(HomeFixture.vehicleA.title), findsOneWidget);
    },
  );

  testWidgets(
    'Home notification inbox retains unread on open, marks all only explicitly',
    (tester) async {
      await openHome(tester, HomePreviewScenario.multiple);
      final notification = find.byWidgetPredicate(
        (w) =>
            w is BaterikuHeaderAction &&
            w.kind == BaterikuHeaderActionKind.alert,
      );
      expect(tester.getSize(notification), const Size(48, 48));
      expect(
        tester
            .widget<SvgPicture>(
              find.descendant(
                of: notification,
                matching: find.byType(SvgPicture),
              ),
            )
            .colorFilter,
        const ColorFilter.mode(
          BaterikuSemanticColors.surfaceAssistance,
          BlendMode.srcIn,
        ),
      );
      expect(
        tester
            .element(notification)
            .findAncestorWidgetOfExactType<Row>()!
            .children,
        contains(tester.widget<BaterikuHeaderAction>(notification)),
      );
      await tap(tester, notification);
      expect(find.text('Unread (2)'), findsOneWidget);
      expect(
        tester.getCenter(find.text('All (5)')).dy,
        closeTo(tester.getCenter(find.text('Unread (2)')).dy, 1),
      );
      await tap(tester, find.text('Unread (2)'));
      expect(find.text('Service booking confirmed'), findsOneWidget);
      expect(find.text('Battery order placed'), findsOneWidget);
      await tap(tester, find.text('Battery order placed'));
      expect(find.text('BAT-20481'), findsOneWidget);
      expect(
        tester.widget<BaterikuButton>(button('View purchase')).onPressed,
        isNull,
      );
      await tap(
        tester,
        find.byWidgetPredicate(
          (w) =>
              w is BaterikuHeaderAction &&
              w.kind == BaterikuHeaderActionKind.back,
        ),
      );
      expect(find.text('Unread (2)'), findsOneWidget);
      await tap(tester, find.text('Mark all read'));
      expect(find.text('Unread (0)'), findsOneWidget);
      await tap(
        tester,
        find.byWidgetPredicate(
          (w) =>
              w is BaterikuHeaderAction &&
              w.kind == BaterikuHeaderActionKind.back,
        ),
      );
      expect(notification, findsNothing);
      final readNotification = find.byWidgetPredicate(
        (w) =>
            w is BaterikuHeaderAction &&
            w.kind == BaterikuHeaderActionKind.notification,
      );
      expect(readNotification, findsOneWidget);
      expect(tester.getSize(readNotification), const Size(48, 48));
      final action = tester.widget<TextButton>(
        find.descendant(
          of: readNotification,
          matching: find.byType(TextButton),
        ),
      );
      expect(action.style!.backgroundColor!.resolve({}), Colors.transparent);
      expect(
        action.style!.backgroundColor!.resolve({WidgetState.pressed}),
        BaterikuSemanticColors.surfaceSoft,
      );
    },
  );

  testWidgets(
    'conditional partner and branch fixtures navigate exact identities and hide in normal Home',
    (tester) async {
      await openHome(tester, HomePreviewScenario.guest);
      await tester.scrollUntilVisible(button('Explore Marketplace'), 180);
      expect(find.text('Help driver get moving again'), findsNothing);
      expect(button('View details'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await openHome(tester, HomePreviewScenario.partners);
      await tester.scrollUntilVisible(
        find.text('Visit our website →'),
        180,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .first,
      );
      await tap(tester, find.text('Visit our website →'));
      await tap(tester, button('Continue'));
      expect(find.text('https://example.test/woksop'), findsOneWidget);
      await tap(tester, button('Go back'));
      await tap(tester, button('Cancel'));
      expect(button('View details'), findsNothing);
      expect(find.text('BGarage Puncak Alam'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await openHome(tester, HomePreviewScenario.branches);
      await tester.scrollUntilVisible(
        find.text('BGarage Puncak Alam'),
        180,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .first,
      );
      final card = find.byKey(const ValueKey('branch-fixture-branch-alam'));
      expect(find.text('Visit our website →'), findsNothing);
      // Select by the scoped branch card, not by repeated button label.
      final scoped = find.descendant(
        of: card,
        matching: button('View details'),
      );
      await tap(tester, scoped);
      expect(find.text('Garage details'), findsOneWidget);
      expect(find.text('BGarage Puncak Alam'), findsOneWidget);
      expect(
        tester.widget<BaterikuButton>(button('Call garage')).onPressed,
        isNull,
      );
      await tap(tester, button('Book service'));
      expect(
        find.text('Branch reference: fixture-branch-alam'),
        findsOneWidget,
      );
    },
  );

  for (final scenario in [
    HomePreviewScenario.returning,
    HomePreviewScenario.multiple,
  ]) {
    testWidgets(
      'HOME-11 all nine category/destination returns preserve tab in ${scenario.name}',
      (tester) async {
        await openHome(tester, scenario);
        for (final category in ['Roadside', 'Car Services', 'Essential']) {
          await tester.scrollUntilVisible(find.text(category), 120);
          await tap(tester, find.text(category));
          for (final destination in ['Marketplace', 'My Garage', 'Account']) {
            await tap(tester, find.text(destination));
            if (destination == 'Account') {
              expect(find.text('Your Bateriku account'), findsOneWidget);
              await tap(tester, find.text('Home'));
            } else if (destination == 'My Garage') {
              expect(find.text('My Garage'), findsWidgets);
              expect(button('+ Add Vehicle'), findsOneWidget);
              await tap(tester, find.text('Home'));
            } else {
              expect(
                find.text('Development fixture destination'),
                findsOneWidget,
              );
              await tap(tester, button('Back to Home'));
            }
            final selectedTab = find.byWidgetPredicate(
              (w) => w is BaterikuTab && w.label == category && w.selected,
            );
            expect(selectedTab, findsOneWidget);
          }
        }
      },
    );
  }

  testWidgets('Home event observer receives only fixed non-sensitive fields', (
    tester,
  ) async {
    final events = <HomeEvent>[];
    await tester.pumpWidget(
      CustomerJourneyPreviewApp(
        scenario: HomePreviewScenario.partial,
        events: HomeEvents(events.add),
      ),
    );
    await tester.pumpAndSettle();
    expect(events.any((e) => e.kind == HomeEventKind.viewed), isTrue);
    expect(
      events.any(
        (e) =>
            e.kind == HomeEventKind.sectionLoad &&
            e.outcome == HomeEventOutcome.failure &&
            e.section == HomeDataSection.vehicles,
      ),
      isTrue,
    );
    await tap(tester, button('Retry Your vehicle'));
    expect(
      events.any(
        (e) =>
            e.kind == HomeEventKind.sectionLoad &&
            e.outcome == HomeEventOutcome.recovery,
      ),
      isTrue,
    );
    await tester.scrollUntilVisible(button('Call Bateriku'), -150);
    await tap(tester, button('Call Bateriku'));
    expect(
      events.any(
        (e) =>
            e.kind == HomeEventKind.urgentCallSelected &&
            e.outcome == HomeEventOutcome.entry,
      ),
      isTrue,
    );
    expect(events.toString(), isNot(contains(HomeFixture.vehicleA.title)));
    expect(events.toString(), isNot(contains('Shah Alam')));
  });
  testWidgets(
    'HOME-05 reminder follows selected vehicle and booking remains unchanged',
    (tester) async {
      await openHome(tester, HomePreviewScenario.multiple);
      expect(button('Maintenance reminder'), findsOneWidget);
      await tap(tester, find.text('Change vehicle  →'));
      await tap(tester, button(HomeFixture.vehicleB.title));
      expect(find.text(HomeFixture.vehicleB.title), findsOneWidget);
      expect(button('Maintenance reminder'), findsNothing);
      expect(find.text('Active roadside request'), findsOneWidget);
      await tap(tester, find.text('Change vehicle  →'));
      await tap(tester, button(HomeFixture.vehicleA.title));
      await tap(tester, button('Maintenance reminder'));
      expect(find.text('Vehicle Details'), findsOneWidget);
      expect(find.text('VKE 4821 · Honda City'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Active roadside request'), findsOneWidget);
    },
  );

  test('HOME-06 appointment and recent-record priority use provider-normalized outcomes', () async {
    final session = ConfirmedSession(accountId: 'fixture-known');
    final navigation = AppNavigationController(
      initialAccountId: session.accountId,
      accessPolicy: (_) => RouteAccess.public,
      resolveRecord: (_, _) async => RecordAccess.authorized,
    );
    HomeBooking booking(
      String id, {
      DateTime? appointment,
      required DateTime updated,
    }) => HomeBooking(
      reference: (id: id, fulfilment: FulfilmentContext.workshopBooking),
      title: 'Fixture service',
      status: 'Active',
      vehicleId: 'fixture-vehicle',
      location: 'Fixture location',
      updatedAt: updated,
      confirmedAppointment: appointment,
    );
    final earlier = booking(
      'earlier',
      appointment: DateTime.utc(2027, 1, 5),
      updated: DateTime.utc(2026, 12, 1),
    );
    final later = booking(
      'later',
      appointment: DateTime.utc(2027, 1, 7),
      updated: DateTime.utc(2026, 12, 2),
    );
    final recent = booking('recent', updated: DateTime.utc(2026, 12, 4));
    final old = booking('old', updated: DateTime.utc(2026, 12, 3));
    var active = [recent, later, earlier, old];
    final controller = HomeDashboardController(
      session: session,
      navigation: navigation,
      loadVehicles: (_, _) async => const ReadEmpty(),
      loadBookings: (_, _) async => ReadValue(active),
      loadUnread: (_, _) async => const ReadValue(false),
    );
    addTearDown(() {
      controller.dispose();
      navigation.dispose();
      session.dispose();
    });
    await controller.load();
    expect(controller.featuredBooking, earlier);
    active = [old, recent];
    await controller.retryBookings();
    expect(controller.featuredBooking, recent);
  });
}
