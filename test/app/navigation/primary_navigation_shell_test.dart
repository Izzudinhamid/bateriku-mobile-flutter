import 'package:bateriku_ui/app/navigation/app_route.dart';
import 'package:bateriku_ui/app/navigation/primary_navigation_shell.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_button.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_navigation.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_navigation_rows.dart';
import 'package:bateriku_ui/features/account/account_history_screen.dart';
import 'package:bateriku_ui/features/account/account_screen.dart';
import 'package:bateriku_ui/features/garage/garage_flow.dart';
import 'package:bateriku_ui/features/home/home_dashboard_screen.dart';
import 'package:bateriku_ui/home_preview/customer_journey_preview.dart';
import 'package:bateriku_ui/home_preview/garage_fixture.dart';
import 'package:bateriku_ui/home_preview/home_fixture.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_otp_preview.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_phone_preview.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Finder get bar => find.byType(BaterikuBottomNavigation);
Finder tab(BaterikuDestination destination) =>
    find.descendant(of: bar, matching: find.text(destination.defaultLabel));
Finder action(String label) =>
    find.byWidgetPredicate((w) => w is BaterikuButton && w.label == label);
Finder shortcut(String title) =>
    find.byWidgetPredicate((w) => w is BaterikuShortcutRow && w.title == title);

Future<void> start(WidgetTester tester, {bool qa = false}) async {
  await tester.pumpWidget(
    CustomerJourneyPreviewApp(
      scenario: HomePreviewScenario.returning,
      garageScenario: GaragePreviewScenario.source,
      accountQa: qa,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> switchTab(
  WidgetTester tester,
  BaterikuDestination destination,
) async {
  await tester.tap(tab(destination));
  await tester.pump(); // The first frame must already show the selected root.
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'all primary selections update in one frame without moving or replacing the bar',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await start(tester);
      final element = tester.element(bar);
      final bounds = tester.getRect(bar);
      final root = ModalRoute.of(
        tester.element(find.byType(PrimaryNavigationShell)),
      );
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      final expected = {
        BaterikuDestination.home: find.byType(HomeDashboardScreen),
        BaterikuDestination.marketplace: find.text(
          'Development fixture destination',
        ),
        BaterikuDestination.vehicle: find.byType(GarageFlow),
        BaterikuDestination.account: find.byType(AccountScreen),
      };
      for (final destination in [
        BaterikuDestination.marketplace,
        BaterikuDestination.vehicle,
        BaterikuDestination.account,
        BaterikuDestination.home,
        BaterikuDestination.account,
        BaterikuDestination.marketplace,
        BaterikuDestination.vehicle,
        BaterikuDestination.home,
      ]) {
        await switchTab(tester, destination);
        expect(
          tester.widget<BaterikuBottomNavigation>(bar).selected,
          destination,
        );
        expect(tester.element(bar), same(element));
        expect(tester.getRect(bar), bounds);
        expect(expected[destination], findsOneWidget);
        for (final other in expected.entries.where(
          (entry) => entry.key != destination,
        )) {
          expect(other.value, findsNothing);
        }
        expect(navigator.canPop(), isFalse);
        expect(
          ModalRoute.of(tester.element(find.byType(PrimaryNavigationShell))),
          same(root),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.getRect(bar), bounds);
        expect(tester.element(bar), same(element));
      }
    },
  );

  testWidgets(
    'retained tab search, Home category and scroll, and acknowledged reads survive switches',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await start(tester);
      final home = tester
          .widget<HomeDashboardScreen>(find.byType(HomeDashboardScreen))
          .controller;
      home.selectCategory(HomeCategory.carServices);
      await tester.pumpAndSettle();
      final homeScroll = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byType(HomeDashboardScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      homeScroll.position.jumpTo(100);
      await tester.pumpAndSettle();
      final homeOffset = homeScroll.position.pixels;
      final homeRead = home.vehicles.state;

      await switchTab(tester, BaterikuDestination.vehicle);
      await tester.pumpAndSettle();
      final garage = tester
          .widget<GarageFlow>(find.byType(GarageFlow))
          .controller;
      final garageRead = garage.vehicles.state;
      await tester.enterText(find.byType(TextField), 'ABC1234521');
      await tester.pumpAndSettle();
      final search = tester
          .widget<EditableText>(find.byType(EditableText))
          .controller;
      expect(search.text, 'ABC1234521');
      expect(find.text('Proton S70'), findsNothing);
      expect(find.text('Proton eMas 5 Mk1'), findsOneWidget);

      await switchTab(tester, BaterikuDestination.account);
      await tester.pumpAndSettle();
      final account = tester
          .widget<AccountScreen>(find.byType(AccountScreen))
          .controller;
      final accountRead = account.summary.state;
      final accountScroll = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byType(AccountScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      accountScroll.position.jumpTo(accountScroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      final accountOffset = accountScroll.position.pixels;
      await switchTab(tester, BaterikuDestination.home);
      expect(home.category, HomeCategory.carServices);
      expect(homeScroll.position.pixels, homeOffset);
      expect(home.vehicles.state, same(homeRead));
      await switchTab(tester, BaterikuDestination.vehicle);
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller,
        same(search),
      );
      expect(search.text, 'ABC1234521');
      expect(garage.vehicles.state, same(garageRead));
      await switchTab(tester, BaterikuDestination.account);
      expect(account.summary.state, same(accountRead));
      expect(accountScroll.position.pixels, accountOffset);
    },
  );

  testWidgets(
    'Account shortcut Back restores Account and detail keeps native iOS transitions',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await start(tester);
      await switchTab(tester, BaterikuDestination.account);
      await tester.pumpAndSettle();
      await tapVisible(tester, shortcut('My Garage'));
      expect(
        tester.widget<BaterikuBottomNavigation>(bar).selected,
        BaterikuDestination.vehicle,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        tester.widget<BaterikuBottomNavigation>(bar).selected,
        BaterikuDestination.account,
      );
      await tapVisible(tester, shortcut('Orders & bookings'));
      final route =
          ModalRoute.of(tester.element(find.byType(AccountHistoryScreen)))!
              as PageRoute;
      expect(route.transitionDuration, greaterThan(Duration.zero));
      expect(route.reverseTransitionDuration, greaterThan(Duration.zero));
      expect(route.popGestureEnabled, isTrue);
      // The detail route remains a native iOS swipe-back route.
      await tester.dragFrom(const Offset(1, 200), const Offset(700, 0));
      await tester.pumpAndSettle();
      expect(find.byType(AccountScreen), findsOneWidget);
      expect(
        tester.widget<BaterikuBottomNavigation>(bar).selected,
        BaterikuDestination.account,
      );
    },
  );

  testWidgets('account switching and sign-out dispose old cached tab state', (
    tester,
  ) async {
    await start(tester, qa: true);
    await switchTab(tester, BaterikuDestination.vehicle);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'ABS12345');
    await tester.pumpAndSettle();
    final original = tester.element(find.byType(GarageFlow));
    await switchTab(tester, BaterikuDestination.account);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      action('Fixture switch account'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tapVisible(tester, action('Fixture switch account'));
    expect(original.mounted, isFalse);
    expect(find.byType(GarageFlow, skipOffstage: false), findsNothing);
    expect(find.text('No vehicle added'), findsOneWidget);
    await switchTab(tester, BaterikuDestination.vehicle);
    await tester.pumpAndSettle();
    expect(find.text('Your vehicles, in one place'), findsOneWidget);
    expect(find.text('ABS12345'), findsNothing);
    await switchTab(tester, BaterikuDestination.account);
    await tester.pumpAndSettle();
    await tapVisible(tester, action('Sign out'));
    expect(find.text('Welcome to Bateriku'), findsOneWidget);
    expect(
      find.byType(PrimaryNavigationShell, skipOffstage: false),
      findsNothing,
    );
    await tapVisible(tester, action('Sign in'));
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      isEmpty,
    );
    await tester.enterText(
      find.byType(TextField),
      OnboardingPhoneFixture.sampleNumber,
    );
    await tester.pumpAndSettle();
    await tapVisible(tester, action('Continue'));
    await tester.enterText(
      find.byKey(const ValueKey('onboarding-otp-editor')),
      OnboardingOtpFixture.sampleCode,
    );
    await tester.pumpAndSettle();
    await tapVisible(tester, action('Continue to Home'));
    await switchTab(tester, BaterikuDestination.vehicle);
    await tester.pumpAndSettle();
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      isEmpty,
    );
  });
}
