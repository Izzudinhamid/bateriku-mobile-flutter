import 'dart:async';

import 'package:bateriku_ui/app/navigation/app_navigation_controller.dart';
import 'package:bateriku_ui/app/navigation/app_route.dart';
import 'package:bateriku_ui/app/state/confirmed_session.dart';
import 'package:bateriku_ui/app/state/screen_data.dart';
import 'package:bateriku_ui/design_system/theme/bateriku_theme.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_app_header.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_button.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_stacked_footer.dart';
import 'package:bateriku_ui/features/onboarding/onboarding_entry.dart';
import 'package:bateriku_ui/features/onboarding/screens/onboarding_splash_screen.dart';
import 'package:bateriku_ui/features/onboarding/screens/onboarding_walkthrough_screen.dart';
import 'package:bateriku_ui/features/onboarding/screens/onboarding_welcome_screen.dart';
import 'package:bateriku_ui/features/onboarding/state/onboarding_entry_controller.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_preview_app.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late ConfirmedSession session;
  late AppNavigationController navigation;

  setUp(() {
    session = ConfirmedSession(accountId: 'old-account');
    navigation = AppNavigationController(
      accessPolicy: (_) => RouteAccess.public,
      resolveRecord: (_, _) async => RecordAccess.authorized,
      initialAccountId: 'old-account',
    );
  });
  tearDown(() {
    session.dispose();
    navigation.dispose();
  });

  OnboardingEntryController controller(OnboardingSessionReader reader) {
    final entry = OnboardingEntryController(
      readSession: reader,
      session: session,
      navigation: navigation,
    );
    addTearDown(entry.dispose);
    return entry;
  }

  test(
    'a confirmed startup session reaches Home with a fresh session boundary',
    () async {
      await navigation.open(const AppRoute.account());
      final entry = controller(
        () async => const ReadValue(ValidSession('confirmed-account')),
      );
      await entry.start();
      expect(entry.phase, OnboardingEntryPhase.signedInHome);
      expect(session.accountId, 'confirmed-account');
      expect(navigation.accountId, 'confirmed-account');
      expect(navigation.current.route, const AppRoute.home());
      expect(navigation.entries, hasLength(1));
    },
  );

  test(
    'expired and malformed sessions clear previous private route context',
    () async {
      await navigation.open(const AppRoute.account());
      var outcome = const ReadValue<OnboardingSession>(ExpiredSession());
      final entry = controller(() async => outcome);
      await entry.start();
      expect(entry.phase, OnboardingEntryPhase.welcome);
      expect(session.accountId, isNull);
      expect(navigation.accountId, isNull);
      expect(navigation.entries, hasLength(1));
      outcome = const ReadValue(ValidSession(' '));
      await entry.start();
      expect(entry.phase, OnboardingEntryPhase.recovery);
      expect(session.accountId, isNull);
    },
  );

  test(
    'newer session lookup wins over a delayed authenticated response',
    () async {
      final pending = Completer<ReadOutcome<OnboardingSession>>();
      var calls = 0;
      final entry = controller(() async {
        calls++;
        return calls == 1
            ? await pending.future
            : const ReadValue(ExpiredSession());
      });
      final first = entry.start();
      expect(entry.phase, OnboardingEntryPhase.splash);
      await entry.start();
      pending.complete(const ReadValue(ValidSession('stale-account')));
      await first;
      expect(entry.phase, OnboardingEntryPhase.welcome);
      expect(session.accountId, isNull);
      expect(navigation.accountId, isNull);
    },
  );

  testWidgets('splash stays visible while session lookup is pending', (
    tester,
  ) async {
    final pending = Completer<ReadOutcome<OnboardingSession>>();
    final entry = controller(() => pending.future);
    await tester.pumpWidget(
      MaterialApp(
        theme: BaterikuTheme.verifiedLight,
        home: OnboardingEntry(
          controller: entry,
          buildSignedInHome: (_) => const Text('Home'),
          openAuth: (_, _) async {},
        ),
      ),
    );
    expect(find.byType(OnboardingSplashScreen), findsOneWidget);
    pending.complete(const ReadValue(SignedOutSession(showWalkthrough: true)));
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingWalkthroughScreen), findsOneWidget);
    expect(find.text('Less Worry.\nMore Journeys.'), findsOneWidget);
  });

  testWidgets(
    'first-run pages lead to Welcome and Back returns to the third page',
    (tester) async {
      final entry = controller(
        () async => const ReadValue(SignedOutSession(showWalkthrough: true)),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: BaterikuTheme.verifiedLight,
          home: OnboardingEntry(
            controller: entry,
            buildSignedInHome: (_) => const Text('Home'),
            openAuth: (_, _) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Less Worry.\nMore Journeys.'), findsOneWidget);
      await tester.tap(find.widgetWithText(BaterikuButton, 'Next'));
      await tester.pumpAndSettle();
      expect(find.text('On the Road,\nWe\'re By Your Side!'), findsOneWidget);
      await tester.tap(find.widgetWithText(BaterikuButton, 'Next'));
      await tester.pumpAndSettle();
      expect(find.text('Trusted by Pros,\nFor Performance!'), findsOneWidget);
      await tester.tap(
        find.widgetWithText(BaterikuButton, 'Let’s get started'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Welcome to Bateriku'), findsOneWidget);
      expect(find.byType(BaterikuStackedFooter), findsOneWidget);
      await tester.tap(find.byType(BaterikuHeaderAction));
      await tester.pumpAndSettle();
      expect(find.text('Trusted by Pros,\nFor Performance!'), findsOneWidget);
    },
  );

  testWidgets(
    'auth handoffs retain their intent and restore Welcome on return',
    (tester) async {
      final entry = controller(
        () async => const ReadValue(SignedOutSession(showWalkthrough: false)),
      );
      final intents = <OnboardingAuthIntent>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: BaterikuTheme.verifiedLight,
          home: OnboardingEntry(
            controller: entry,
            buildSignedInHome: (_) => const Text('Home'),
            openAuth: (context, intent) async {
              expect(navigation.current.route, const AppRoute.signIn());
              intents.add(intent);
              await Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => Scaffold(
                    body: BaterikuButton(
                      label: 'Cancel handoff',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final label in ['Create an account', 'Sign in']) {
        await tester.tap(find.widgetWithText(BaterikuButton, label));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(BaterikuButton, 'Cancel handoff'));
        await tester.pumpAndSettle();
        expect(find.text('Welcome to Bateriku'), findsOneWidget);
        expect(navigation.current.route, const AppRoute.home());
      }
      expect(intents, [
        OnboardingAuthIntent.createAccount,
        OnboardingAuthIntent.signIn,
      ]);
      expect(session.accountId, isNull);
    },
  );

  testWidgets(
    'retry moves from session recovery to the permitted Welcome path',
    (tester) async {
      await tester.pumpWidget(const OnboardingPreviewApp());
      await tester.scrollUntilVisible(
        find.widgetWithText(BaterikuButton, 'Session lookup fails, then retry'),
        250,
      );
      await tester.ensureVisible(
        find.widgetWithText(BaterikuButton, 'Session lookup fails, then retry'),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(BaterikuButton, 'Session lookup fails, then retry'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Unable to check your session'), findsOneWidget);
      await tester.tap(find.widgetWithText(BaterikuButton, 'Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Welcome to Bateriku'), findsOneWidget);
    },
  );

  testWidgets(
    'valid fixture reaches Home handoff and manual location returns safely',
    (tester) async {
      await tester.pumpWidget(const OnboardingPreviewApp());
      final validSession = find.widgetWithText(BaterikuButton, 'Valid session');
      await tester.scrollUntilVisible(validSession, 250);
      await tester.ensureVisible(validSession);
      await tester.pumpAndSettle();
      await tester.tap(validSession);
      await tester.pumpAndSettle();
      expect(find.text('Signed-in Home handoff'), findsOneWidget);
      await tester.tap(
        find.widgetWithText(BaterikuButton, 'Manual location handoff'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Manual location handoff'), findsOneWidget);
      await tester.tap(
        find.widgetWithText(BaterikuButton, 'Choose location manually'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Choose a service location'), findsOneWidget);
      await tester.tap(
        find.widgetWithText(BaterikuButton, 'Use this location'),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('New-service location: Shah Alam, Selangor'),
        findsOneWidget,
      );
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Signed-in Home handoff'), findsOneWidget);
    },
  );

  testWidgets(
    'entry pages support 360 by 640, safe areas and 2x text without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final entry = controller(
        () async => const ReadValue(SignedOutSession(showWalkthrough: true)),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: BaterikuTheme.verifiedLight,
          builder: (_, child) => MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 640),
              textScaler: TextScaler.linear(2),
              padding: EdgeInsets.only(top: 44, bottom: 34),
            ),
            child: child!,
          ),
          home: OnboardingEntry(
            controller: entry,
            buildSignedInHome: (_) => const Text('Home'),
            openAuth: (_, _) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final label in ['Next', 'Next', 'Let’s get started']) {
        expect(tester.takeException(), isNull);
        await tester.tap(find.widgetWithText(BaterikuButton, label));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
      expect(find.byType(OnboardingWelcomeScreen), findsOneWidget);
      final primary = tester.getRect(
        find.widgetWithText(BaterikuButton, 'Create an account'),
      );
      final secondary = tester.getRect(
        find.widgetWithText(BaterikuButton, 'Sign in'),
      );
      expect(secondary.top - primary.bottom, 16);
      expect(secondary.bottom, lessThanOrEqualTo(606));
    },
  );

  testWidgets('Welcome actions are reachable through keyboard traversal', (
    tester,
  ) async {
    var created = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: BaterikuTheme.verifiedLight,
        home: OnboardingWelcomeScreen(
          onBack: () {},
          onCreateAccount: () => created++,
          onSignIn: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(created, 1);
  });

  testWidgets(
    'wide reference includes approved hero and keeps actions accessible',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: BaterikuTheme.verifiedLight,
          home: OnboardingWelcomeScreen(
            layout: OnboardingWelcomeLayout.wideReference,
            onBack: () {},
            onCreateAccount: () {},
            onSignIn: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Image), findsOneWidget);
      expect(find.widgetWithText(BaterikuButton, 'Sign in'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
