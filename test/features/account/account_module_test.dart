import 'dart:async';

import 'package:bateriku_ui/app/navigation/app_navigation_controller.dart';
import 'package:bateriku_ui/app/state/confirmed_session.dart';
import 'package:bateriku_ui/app/state/screen_data.dart';
import 'package:bateriku_ui/design_system/assets/bateriku_assets.dart';
import 'package:bateriku_ui/design_system/tokens/bateriku_tokens.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_button.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_navigation_rows.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_app_header.dart';
import 'package:bateriku_ui/features/account/account_history_screen.dart';
import 'package:bateriku_ui/features/account/account_screen.dart';
import 'package:bateriku_ui/features/account/state/account_controller.dart';
import 'package:bateriku_ui/features/home/home_dashboard_screen.dart';
import 'package:bateriku_ui/features/onboarding/onboarding_entry.dart';
import 'package:bateriku_ui/home_preview/account_fixture.dart';
import 'package:bateriku_ui/home_preview/customer_journey_preview.dart';
import 'package:bateriku_ui/home_preview/home_fixture.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_otp_preview.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_phone_preview.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_profile_fixture.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../home/home_dashboard_test.dart' show button, tap;

Finder shortcut(String label) => find.byWidgetPredicate(
  (widget) => widget is BaterikuShortcutRow && widget.title == label,
);

Future<void> begin(
  WidgetTester tester,
  HomePreviewScenario home, {
  AccountPreviewScenario account = AccountPreviewScenario.standard,
  bool qa = false,
}) async {
  await tester.pumpWidget(
    CustomerJourneyPreviewApp(
      scenario: home,
      accountScenario: account,
      accountQa: qa,
    ),
  );
  await tester.pumpAndSettle();
  await tap(tester, find.text('Account'));
}

Future<void> openHistory(WidgetTester tester) =>
    tap(tester, shortcut('Orders & bookings'));

Finder headerAction(BaterikuHeaderActionKind kind) => find.byWidgetPredicate(
  (widget) => widget is BaterikuHeaderAction && widget.kind == kind,
);
Future<void> back(WidgetTester tester) =>
    tap(tester, headerAction(BaterikuHeaderActionKind.back));

Future<void> authenticate(WidgetTester tester) async {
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
}

void main() {
  test('ACCT-02 and ACCT-07 deduplicate exact reference only', () {
    final records = distinctHistory([
      AccountFixture.installation,
      AccountFixture.shipment,
      AccountFixture.installation,
    ]);
    expect(records, [AccountFixture.installation, AccountFixture.shipment]);
    expect(records.first.title, records.last.title);
    expect(records.first.reference.id, records.last.reference.id);
    expect(
      records.first.reference.fulfilment,
      isNot(records.last.reference.fulfilment),
    );
  });

  test('ACCT-02 only explicit empty is confirmed empty', () async {
    final session = ConfirmedSession(accountId: 'demo');
    var empty = false;
    final controller = AccountController(
      session: session,
      loadSummary: (_, _) async =>
          const ReadValue((newCustomer: true, points: 0)),
      loadHistory: (_, _) async =>
          empty ? const ReadEmpty() : const ReadValue(<AccountHistoryRecord>[]),
    );
    addTearDown(controller.dispose);
    await controller.loadHistory();
    expect(controller.history.state.phase, ReadPhase.unknown);
    empty = true;
    await controller.loadHistory();
    expect(controller.history.state.phase, ReadPhase.empty);
  });

  test('ACCT-07 and ACCT-10 reject stale history and summary after refresh and session replacement', () async {
    final session = ConfirmedSession(accountId: 'old');
    final reads = <Completer<ReadOutcome<List<AccountHistoryRecord>>>>[];
    final summary = Completer<ReadOutcome<AccountSummary>>();
    final controller = AccountController(
      session: session,
      loadSummary: (_, account) => account == 'old'
          ? summary.future
          : Future.value(const ReadValue((newCustomer: true, points: 0))),
      loadHistory: (_, _) {
        final completer = Completer<ReadOutcome<List<AccountHistoryRecord>>>();
        reads.add(completer);
        return completer.future;
      },
    );
    addTearDown(controller.dispose);
    final oldSummary = controller.loadSummary();
    final older = controller.loadHistory();
    final newer = controller.loadHistory();
    reads[1].complete(const ReadValue([AccountFixture.installation]));
    await newer;
    reads[0].complete(const ReadValue([AccountFixture.roadside]));
    await older;
    expect(controller.history.state.currentData, [AccountFixture.installation]);
    final pending = controller.loadHistory();
    session.replace('new');
    expect(controller.history.state.data, isNull);
    final fresh = controller.loadHistory();
    reads[3].complete(const ReadEmpty());
    await fresh;
    reads[2].complete(const ReadValue([AccountFixture.roadside]));
    summary.complete(const ReadValue((newCustomer: false, points: 350)));
    await Future.wait([pending, oldSummary]);
    expect(controller.history.state.phase, ReadPhase.empty);
    expect(controller.summary.state.currentData?.points, 0);
    session.replace(null);
    expect(controller.history.state.data, isNull);
    expect(controller.summary.state.data, isNull);
  });

  test(
    'ACCT-09 acknowledged booking is idempotent and account scoped',
    () async {
      final home = HomeFixture(HomePreviewScenario.noVehicle);
      final fixture = AccountFixture(home, AccountPreviewScenario.standard);
      addTearDown(home.dispose);
      final account = OnboardingProfileFixture.accountId;
      expect(await fixture.loadHistory('', account), isA<ReadEmpty>());
      expect(home.confirmFixtureBooking(null), isNull);
      final booking = home.confirmFixtureBooking(account)!;
      expect(home.confirmFixtureBooking(account), same(booking));
      final records = fixture.records(account);
      expect(records.single.reference, booking.reference);
      expect(
        await fixture.resolveRecord(booking.reference, account),
        RecordAccess.authorized,
      );
      expect(
        await fixture.resolveRecord(
          booking.reference,
          OnboardingOtpFixture.accountId,
        ),
        RecordAccess.missing,
      );
      expect(
        await fixture.resolveRecord(booking.reference, null),
        RecordAccess.unauthorized,
      );
    },
  );

  testWidgets(
    'ACCT-01 and ACCT-03 guest has only the approved sign-in card and returns to Home',
    (tester) async {
      await begin(tester, HomePreviewScenario.guest);
      expect(find.text('Your Bateriku account'), findsOneWidget);
      expect(button('Sign in or create an account'), findsOneWidget);
      expect(button('Sign out'), findsNothing);
      expect(shortcut('Orders & bookings'), findsNothing);
      expect(find.textContaining('BPoint available'), findsNothing);
      await tap(tester, button('Sign in or create an account'));
      expect(button('Create an account'), findsOneWidget);
      await back(tester);
      expect(button('Sign in or create an account'), findsOneWidget);
      await tap(tester, find.text('Home'));
      expect(find.text('Roadside'), findsOneWidget);
    },
  );

  testWidgets(
    'ACCT-03 and ACCT-06 new customer confirmed empty and Marketplace return',
    (tester) async {
      await begin(tester, HomePreviewScenario.noVehicle);
      expect(find.text('0 BPoint available'), findsOneWidget);
      await openHistory(tester);
      expect(find.text('No orders or bookings yet'), findsOneWidget);
      await tap(tester, button('Explore Marketplace'));
      expect(find.text('Development fixture destination'), findsOneWidget);
      await tap(tester, button('Return to origin'));
      expect(find.text('No orders or bookings yet'), findsOneWidget);
      await back(tester);
      await tester.scrollUntilVisible(shortcut('Rewards'), -120);
      expect(find.text('0 BPoint available'), findsOneWidget);
    },
  );

  testWidgets('ACCT-05 signed-in shortcuts return to Account', (tester) async {
    await begin(tester, HomePreviewScenario.returning);
    expect(find.text('350 BPoint available'), findsOneWidget);
    expect(
      tester.widget<BaterikuShortcutRow>(shortcut('Notifications')).icon,
      BaterikuHeaderActionKind.notification.asset,
    );
    expect(
      tester.widget<BaterikuShortcutRow>(shortcut('Orders & bookings')).icon,
      BaterikuAssets.clockIcon,
    );
    for (final title in ['Rewards', 'My Garage']) {
      await tap(tester, shortcut(title));
      if (title == 'My Garage') {
        expect(find.text('Honda City'), findsOneWidget);
        await tap(tester, find.text('Account'));
      } else {
        expect(find.text('Development fixture destination'), findsOneWidget);
        await back(tester);
      }
      expect(shortcut(title), findsOneWidget);
    }
    await tap(tester, shortcut('Notifications'));
    expect(find.text('No notifications yet'), findsOneWidget);
    await back(tester);
    expect(shortcut('Notifications'), findsOneWidget);
  });

  testWidgets(
    'ACCT-07 and ACCT-08 distinct same-title records open exact details and return',
    (tester) async {
      await begin(
        tester,
        HomePreviewScenario.returning,
        account: AccountPreviewScenario.mixed,
      );
      await openHistory(tester);
      expect(shortcut('Battery installation'), findsNWidgets(2));
      await tap(tester, shortcut('Battery installation').first);
      expect(find.text('Installation details'), findsOneWidget);
      expect(
        find.text('Marketplace installation · BTK-I-10293'),
        findsOneWidget,
      );
      await back(tester);
      await tap(tester, shortcut('Battery installation').last);
      expect(find.text('Order details'), findsOneWidget);
      expect(find.text('Marketplace shipment · BTK-I-10293'), findsOneWidget);
      await back(tester);
      await tap(tester, shortcut('Delkor 46B24L 45Ah'));
      expect(find.text('Order progress'), findsOneWidget);
      expect(find.text('Battery order · BAT-20481'), findsOneWidget);
      await tap(tester, find.text('Hide progress'));
      expect(find.text('Show progress'), findsOneWidget);
      await tap(tester, find.text('Show progress'));
      expect(find.text('Hide progress'), findsOneWidget);
      await back(tester);
      expect(shortcut('Delkor 46B24L 45Ah'), findsOneWidget);
      await back(tester);
      expect(shortcut('Orders & bookings'), findsOneWidget);
    },
  );

  for (final (scenario, title) in [
    (AccountPreviewScenario.error, 'Order history couldn’t load'),
    (AccountPreviewScenario.offline, 'Order history · Offline'),
  ]) {
    testWidgets(
      'ACCT-06 ${scenario.name} is distinct from empty and retry recovers',
      (tester) async {
        await begin(tester, HomePreviewScenario.returning, account: scenario);
        await openHistory(tester);
        expect(find.text(title), findsOneWidget);
        expect(find.text('No orders or bookings yet'), findsNothing);
        await tap(tester, button('Try again'));
        expect(shortcut('Delkor 46B24L 45Ah'), findsOneWidget);
      },
    );
  }

  testWidgets('ACCT-03 profile failure leaves shortcut navigation available', (
    tester,
  ) async {
    await begin(
      tester,
      HomePreviewScenario.returning,
      account: AccountPreviewScenario.partial,
    );
    expect(find.text('Account couldn’t load'), findsOneWidget);
    expect(find.text('350 BPoint available'), findsNothing);
    expect(shortcut('Orders & bookings'), findsOneWidget);
    await tap(tester, button('Try again'));
    expect(find.text('350 BPoint available'), findsOneWidget);
  });

  testWidgets(
    'ACCT-06 offline retention is visible but stale records are blocked',
    (tester) async {
      await begin(
        tester,
        HomePreviewScenario.returning,
        account: AccountPreviewScenario.offlineCached,
        qa: true,
      );
      await openHistory(tester);
      await tap(tester, button('Refresh history · fixture QA'));
      expect(find.text('Order history · Offline'), findsOneWidget);
      expect(
        find.textContaining('Showing previously loaded details'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<BaterikuShortcutRow>(shortcut('Delkor 46B24L 45Ah'))
            .onPressed,
        isNull,
      );
      await tap(tester, button('Try again'));
      expect(
        tester
            .widget<BaterikuShortcutRow>(shortcut('Delkor 46B24L 45Ah'))
            .onPressed,
        isNotNull,
      );
    },
  );

  testWidgets('ACCT-04 guest cancellation and exact sign-in resumption', (
    tester,
  ) async {
    await begin(tester, HomePreviewScenario.guest, qa: true);
    await tap(tester, button('Open protected history'));
    await tap(tester, button('Sign in'));
    await tap(tester, headerAction(BaterikuHeaderActionKind.close));
    await back(tester);
    expect(button('Sign in or create an account'), findsOneWidget);
    await tap(tester, button('Open protected history'));
    await tap(tester, button('Sign in'));
    await authenticate(tester);
    expect(find.text('Your activity'), findsOneWidget);
    await back(tester);
    await tester.scrollUntilVisible(shortcut('Rewards'), -120);
    expect(find.text('350 BPoint available'), findsOneWidget);
  });

  testWidgets(
    'ACCT-04 new profile resumes protected history only after confirmation',
    (tester) async {
      await begin(tester, HomePreviewScenario.guest, qa: true);
      await tap(tester, button('Open protected history'));
      await tap(tester, button('Create an account'));
      await authenticate(tester);
      expect(find.text('Let’s complete your profile'), findsOneWidget);
      for (final (key, value) in [
        ('profile-name', OnboardingProfileFixture.sampleName),
        ('profile-email', OnboardingProfileFixture.sampleEmail),
      ]) {
        await tester.enterText(
          find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byType(TextField),
          ),
          value,
        );
      }
      await tester.pumpAndSettle();
      await tap(tester, button('Continue'));
      expect(find.text('No orders or bookings yet'), findsOneWidget);
      await back(tester);
      await tester.scrollUntilVisible(shortcut('Rewards'), -120);
      expect(find.text('0 BPoint available'), findsOneWidget);
    },
  );

  testWidgets(
    'ACCT-08 unauthorized record uses safe recovery without metadata',
    (tester) async {
      await begin(
        tester,
        HomePreviewScenario.returning,
        account: AccountPreviewScenario.unauthorized,
        qa: true,
      );
      await openHistory(tester);
      await tap(tester, shortcut('Delkor 46B24L 45Ah'));
      expect(find.text('Destination unavailable'), findsOneWidget);
      expect(find.textContaining('BAT-20481'), findsNothing);
      await back(tester);
      await tap(tester, button('Refresh history · fixture QA'));
      expect(shortcut('Delkor 46B24L 45Ah'), findsNothing);
      expect(button('Sign in again'), findsOneWidget);
      await tap(tester, button('Sign in again'));
      expect(find.text('Sign in again'), findsOneWidget);
      await tap(tester, button('Continue as guest'));
      await tap(tester, find.text('Account'));
      expect(button('Sign in or create an account'), findsOneWidget);
    },
  );

  testWidgets(
    'ACCT-09 confirmed booking receipt is the same exact history record',
    (tester) async {
      await tester.pumpWidget(
        const CustomerJourneyPreviewApp(
          scenario: HomePreviewScenario.noVehicle,
          accountQa: true,
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Battery Purchase'), 140);
      await tap(tester, find.text('Battery Purchase'));
      await tap(tester, button('Confirm fixture booking'));
      expect(
        find.text('Record: fixture-confirmed-battery-001 · roadsideBattery'),
        findsOneWidget,
      );
      await back(tester);
      await back(tester);
      await tap(tester, find.text('Account'));
      await openHistory(tester);
      expect(shortcut('Battery Replacement'), findsOneWidget);
      await tap(tester, shortcut('Battery Replacement'));
      expect(
        find.textContaining('fixture-confirmed-battery-001'),
        findsOneWidget,
      );
    },
  );

  testWidgets('ACCT-10 account switch resets private Home and Account data', (
    tester,
  ) async {
    await begin(tester, HomePreviewScenario.multiple, qa: true);
    expect(find.text('350 BPoint available'), findsOneWidget);
    await tester.scrollUntilVisible(button('Fixture switch account'), 120);
    await tap(tester, button('Fixture switch account'));
    expect(find.text('No vehicle added'), findsOneWidget);
    expect(find.text('Active roadside request'), findsNothing);
    await tap(tester, find.text('Account'));
    expect(find.text('0 BPoint available'), findsOneWidget);
    await openHistory(tester);
    expect(find.text('No orders or bookings yet'), findsOneWidget);
    await back(tester);
    await tester.scrollUntilVisible(button('Fixture sign out'), 120);
    await tap(tester, button('Fixture sign out'));
    await tap(tester, find.text('Account'));
    expect(button('Sign in or create an account'), findsOneWidget);
    expect(find.textContaining('BPoint available'), findsNothing);
  });

  for (final scenario in [
    HomePreviewScenario.noVehicle,
    HomePreviewScenario.multiple,
  ]) {
    testWidgets(
      'ACCT-10 customer Sign out clears ${scenario.name} session and returns to Welcome',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(360, 800);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await begin(tester, scenario);
        expect(find.text('Internal fixture QA'), findsNothing);
        final account = tester
            .widget<AccountScreen>(find.byType(AccountScreen))
            .controller;
        final home = tester
            .widget<HomeDashboardScreen>(
              find.byType(HomeDashboardScreen, skipOffstage: false),
            )
            .controller;
        await openHistory(tester);
        await back(tester);
        final signOut = button('Sign out');
        await tester.ensureVisible(signOut);
        await tester.pumpAndSettle();
        final action = tester.widget<BaterikuButton>(signOut);
        expect(action.variant, ButtonVariant.ghost);
        expect(action.alignArrowToEnd, isTrue);
        final bounds = tester.getRect(signOut);
        expect(bounds.width, 328);
        expect(bounds.height, BaterikuComponentSizes.buttonBaselineHeight);
        expect(
          bounds.top - tester.getRect(shortcut('Orders & bookings')).bottom,
          BaterikuSpace.space16,
        );
        final arrow = find.descendant(of: signOut, matching: find.text('→'));
        expect(
          tester.getRect(arrow).right,
          closeTo(bounds.right - BaterikuSpace.space24, 0.01),
        );
        final control = tester.widget<TextButton>(
          find.descendant(of: signOut, matching: find.byType(TextButton)),
        );
        expect(control.style!.backgroundColor!.resolve({}), Colors.transparent);
        final style = control.style!.textStyle!.resolve({})!;
        expect(style.fontSize, BaterikuTypography.labelAction.fontSize);
        expect(style.height, 1.25);

        await tap(tester, signOut);
        expect(find.text('Welcome to Bateriku'), findsOneWidget);
        expect(find.byType(AccountScreen), findsNothing);
        expect(find.textContaining('BPoint available'), findsNothing);
        expect(account.session.accountId, isNull);
        expect(account.summary.state.data, isNull);
        expect(account.history.state.data, isNull);
        expect(home.vehicle, isNull);
        expect(home.activeBookings, isEmpty);
        expect(home.hasUnread, isFalse);
        final entry = tester
            .widget<OnboardingEntry>(find.byType(OnboardingEntry))
            .controller;
        expect(entry.navigation.pendingDestination, isNull);
        expect(entry.navigation.entries, hasLength(1));
        expect(
          tester.state<NavigatorState>(find.byType(Navigator)).canPop(),
          isFalse,
        );
        await back(tester);
        expect(find.text('Welcome to Bateriku'), findsOneWidget);
        await tap(tester, button('Sign in'));
        expect(
          tester
              .widget<EditableText>(find.byType(EditableText))
              .controller
              .text,
          isEmpty,
        );
        await authenticate(tester);
        await tap(tester, button('Continue to Home'));
        await tap(tester, find.text('Account'));
        expect(find.text('350 BPoint available'), findsOneWidget);
        expect(button('Sign out'), findsOneWidget);
      },
    );
  }

  testWidgets(
    'ACCT-10 Sign out rejects pending Account and Home startup reads',
    (tester) async {
      await begin(
        tester,
        HomePreviewScenario.loading,
        account: AccountPreviewScenario.loading,
      );
      final account = tester
          .widget<AccountScreen>(find.byType(AccountScreen))
          .controller;
      final home = tester
          .widget<HomeDashboardScreen>(
            find.byType(HomeDashboardScreen, skipOffstage: false),
          )
          .controller;
      expect(account.summary.state.isBusy, isTrue);
      await tap(tester, button('Sign out'));
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Welcome to Bateriku'), findsOneWidget);
      expect(account.summary.state.data, isNull);
      expect(home.vehicles.state.data, isNull);
      expect(home.bookings.state.data, isNull);
      expect(home.unread.state.data, isNull);
    },
  );

  testWidgets('ACCT-06 loading never presents empty history', (tester) async {
    await begin(
      tester,
      HomePreviewScenario.returning,
      account: AccountPreviewScenario.loading,
    );
    expect(find.text('Loading Account…'), findsOneWidget);
    await openHistory(tester);
    expect(find.text('Loading Order history…'), findsOneWidget);
    expect(find.text('No orders or bookings yet'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(shortcut('Delkor 46B24L 45Ah'), findsOneWidget);
  });

  testWidgets(
    'ACCT-04 expiry removes private route and resumes exact authorized record',
    (tester) async {
      await begin(tester, HomePreviewScenario.returning, qa: true);
      await openHistory(tester);
      await tap(tester, shortcut('Battery installation'));
      await tap(tester, button('Expire session · fixture QA'));
      expect(find.text('Sign in again'), findsOneWidget);
      expect(find.textContaining('BTK-I-10293'), findsNothing);
      await tap(tester, button('Sign in'));
      await authenticate(tester);
      expect(find.text('Installation details'), findsOneWidget);
      expect(
        find.text('Marketplace installation · BTK-I-10293'),
        findsOneWidget,
      );
      await back(tester);
      expect(find.text('Roadside'), findsOneWidget);
    },
  );

  testWidgets('ACCT-05 unavailable Rewards recovers to Account', (
    tester,
  ) async {
    await begin(
      tester,
      HomePreviewScenario.returning,
      account: AccountPreviewScenario.unavailable,
    );
    await tap(tester, shortcut('Rewards'));
    expect(find.text('Destination unavailable'), findsOneWidget);
    expect(find.text('350 BPoint available'), findsNothing);
    await back(tester);
    expect(find.text('350 BPoint available'), findsOneWidget);
  });

  testWidgets('ACCT-03 standalone guest sign-in updates the existing Account', (
    tester,
  ) async {
    await begin(tester, HomePreviewScenario.guest);
    await tap(tester, button('Sign in or create an account'));
    await tap(tester, button('Sign in'));
    await authenticate(tester);
    await tap(tester, button('Continue to Home'));
    expect(find.text('350 BPoint available'), findsOneWidget);
    expect(shortcut('Orders & bookings'), findsOneWidget);
    await tap(tester, find.text('Home'));
    expect(find.text('Roadside'), findsOneWidget);
  });

  testWidgets(
    'ACCT-08 history restores the selected row and scroll position on Back',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 480);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await begin(
        tester,
        HomePreviewScenario.returning,
        account: AccountPreviewScenario.mixed,
      );
      await tester.scrollUntilVisible(shortcut('Orders & bookings'), 120);
      await openHistory(tester);
      await tester.scrollUntilVisible(
        shortcut('Battery installation').last,
        120,
      );
      final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
      final offset = scroll.position.pixels;
      await tap(tester, shortcut('Battery installation').last);
      expect(find.text('Order details'), findsOneWidget);
      await back(tester);
      expect(scroll.position.pixels, offset);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Order details'), findsOneWidget);
      await back(tester);
      expect(scroll.position.pixels, offset);
    },
  );

  test('ACCT-09 refreshed fixture history retains all existing records', () {
    final home = HomeFixture(HomePreviewScenario.multiple);
    final fixture = AccountFixture(home, AccountPreviewScenario.mixed);
    addTearDown(home.dispose);
    final account = OnboardingOtpFixture.accountId;
    final initial = fixture
        .records(account)
        .map((record) => record.reference)
        .toSet();
    final booking = home.confirmFixtureBooking(account)!;
    final refreshed = fixture
        .records(account)
        .map((record) => record.reference)
        .toSet();
    expect(refreshed, {...initial, booking.reference});
    expect(home.confirmFixtureBooking(account), same(booking));
    expect(fixture.records(account).length, refreshed.length);
  });

  testWidgets(
    'ACCT-11 compact, 2x text, keyboard navigation and status semantics',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 680);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final semantics = tester.ensureSemantics();

      await begin(tester, HomePreviewScenario.returning);
      await tester.scrollUntilVisible(shortcut('Orders & bookings'), 160);
      await openHistory(tester);
      await tester.scrollUntilVisible(shortcut('Delkor 46B24L 45Ah'), 120);
      expect(
        tester.getSemantics(shortcut('Delkor 46B24L 45Ah')).label,
        contains('Order placed'),
      );
      await tap(tester, shortcut('Delkor 46B24L 45Ah'));
      // The timeline toggle is an accessible keyboard-activatable control.
      await tester.scrollUntilVisible(find.text('Hide progress'), 130);
      await tap(tester, find.text('Hide progress'));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byType(AccountRecordDetailScreen), findsOneWidget);
      expect(find.text('Hide progress'), findsOneWidget);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    },
  );
}
