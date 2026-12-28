import 'dart:async';

import 'package:bateriku_ui/app/navigation/app_navigation_controller.dart';
import 'package:bateriku_ui/app/navigation/app_route.dart';
import 'package:bateriku_ui/app/state/confirmed_session.dart';
import 'package:bateriku_ui/app/state/screen_data.dart';
import 'package:bateriku_ui/app/state/submission_state.dart';
import 'package:bateriku_ui/design_system/theme/bateriku_theme.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_button.dart';
import 'package:bateriku_ui/features/onboarding/state/onboarding_entry_controller.dart';
import 'package:bateriku_ui/features/onboarding/state/onboarding_funnel.dart';
import 'package:bateriku_ui/features/onboarding/state/onboarding_otp_controller.dart';
import 'package:bateriku_ui/features/onboarding/state/onboarding_phone_controller.dart';
import 'package:bateriku_ui/features/onboarding/state/onboarding_profile_controller.dart';
import 'package:bateriku_ui/features/onboarding/screens/onboarding_otp_screen.dart';
import 'package:bateriku_ui/features/onboarding/screens/onboarding_phone_screen.dart';
import 'package:bateriku_ui/features/onboarding/screens/onboarding_profile_screen.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_otp_preview.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_phone_preview.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_preview_app.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_profile_fixture.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_quality_preview.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_session_fixture.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_session_preview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _number = OnboardingPhoneFixture.sampleNumber;
const _code = OnboardingOtpFixture.sampleCode;
const _request = (
  countryId: 'MY',
  dialCode: '+60',
  nationalNumber: _number,
  intent: OnboardingAuthIntent.signIn,
);
final _time = DateTime.utc(2026, 12, 21);
OnboardingOtpChallenge _challenge(String id) => OnboardingOtpChallenge(
  id: id,
  request: _request,
  codeLength: 6,
  resendAvailableAt: _time,
);

void main() {
  test('sign-out, switching and same-account renewal clear all four private resources and route context', () async {
    final fixture = OnboardingSessionFixture();
    addTearDown(fixture.dispose);
    await fixture.load();
    for (final entry in fixture.sections.entries) {
      expect(entry.value.state.data, 'A · ${entry.key.name} fixture');
    }
    expect(fixture.navigation.homeContext.vehicleId, isNotNull);
    final lateA = fixture.load(delayed: true);
    fixture.replace(OnboardingSessionFixture.accountB);
    expect(fixture.navigation.homeContext.vehicleId, isNull);
    expect(fixture.navigation.homeContext.activeBooking, isNull);
    expect(fixture.sections.values.every((c) => c.state.data == null), isTrue);
    await fixture.load();
    fixture.completeDelayed();
    await lateA;
    for (final entry in fixture.sections.entries) {
      expect(entry.value.state.data, 'B · ${entry.key.name} fixture');
    }
    final renewal = fixture.load(delayed: true);
    fixture.replace(OnboardingSessionFixture.accountB);
    fixture.completeDelayed();
    await renewal;
    expect(fixture.sections.values.every((c) => c.state.data == null), isTrue);
    await fixture.load();
    final signOut = fixture.load(delayed: true);
    fixture.replace(null);
    fixture.completeDelayed();
    await signOut;
    expect(fixture.sections.values.every((c) => c.state.data == null), isTrue);
    expect(fixture.navigation.current.route, const AppRoute.home());
    expect(fixture.navigation.homeContext.category, HomeCategory.essential);
    await fixture.load();
    expect(
      fixture.sections.values.every(
        (c) => c.state.phase == ReadPhase.unauthorized,
      ),
      isTrue,
    );
  });

  test('previous private submission and protected intent cannot survive replacement', () async {
    final fixture = OnboardingSessionFixture();
    addTearDown(fixture.dispose);
    final pending = Completer<SubmissionOutcome<String>>();
    final submission = SubmissionController<String, String>(
      session: fixture.session,
      submit: (_, _) => pending.future,
      reconcile: (_, _) async => const SubmissionUncertain(),
    );
    addTearDown(submission.dispose);
    final submit = submission.submit('fixture-a-attempt');
    fixture.replace(null);
    await fixture.navigation.open(const AppRoute.notifications());
    final old = fixture.coordinator.activeAttempt!;
    fixture.replace(null);
    await fixture.navigation.open(const AppRoute.addVehicle());
    final current = fixture.coordinator.activeAttempt!;
    expect(
      await fixture.coordinator.confirm(old, OnboardingSessionFixture.accountA),
      NavigationOutcome.ignored,
    );
    expect(fixture.navigation.pendingDestination, const AppRoute.addVehicle());
    expect(
      await fixture.coordinator.confirm(
        current,
        OnboardingSessionFixture.accountB,
      ),
      NavigationOutcome.opened,
    );
    expect(
      await fixture.coordinator.confirm(
        current,
        OnboardingSessionFixture.accountA,
      ),
      NavigationOutcome.ignored,
    );
    pending.complete(const SubmissionConfirmed('private-A-order'));
    await submit;
    expect(submission.state.confirmedData, isNull);
    expect(fixture.session.accountId, OnboardingSessionFixture.accountB);
  });

  test('late startup reply and cancelled standalone authentication cannot restore a previous account', () async {
    final session = ConfirmedSession();
    final navigation = AppNavigationController(
      accessPolicy: (_) => RouteAccess.signInRequired,
      resolveRecord: (_, _) async => RecordAccess.unavailable,
    );
    final pending = Completer<ReadOutcome<OnboardingSession>>();
    final entry = OnboardingEntryController(
      readSession: () => pending.future,
      session: session,
      navigation: navigation,
    );
    addTearDown(() {
      entry.dispose();
      navigation.dispose();
      session.dispose();
    });
    final start = entry.start();
    entry.replaceSession(null);
    pending.complete(const ReadValue(ValidSession('old-account')));
    await start;
    expect(entry.phase, OnboardingEntryPhase.welcome);
    expect(session.accountId, isNull);
    await navigation.open(const AppRoute.signIn());
    final old = entry.activeAttempt!;
    navigation.back();
    await navigation.open(const AppRoute.signIn());
    final current = entry.activeAttempt!;
    await entry.completeSignIn('old-account', attempt: old);
    expect(entry.activeAttempt, current);
    await entry.completeSignIn('new-account', attempt: current);
    expect(session.accountId, 'new-account');
    await entry.completeSignIn('old-account', attempt: old);
    expect(session.accountId, 'new-account');
  });

  test('cancelled or renewed phone send clears draft and rejects late acknowledgement', () async {
    for (final renew in [false, true]) {
      final session = ConfirmedSession();
      final response = Completer<SubmissionOutcome<PhoneVerificationRequest>>();
      var calls = 0;
      final controller = OnboardingPhoneController(
        countries: const [OnboardingPhoneFixture.malaysia],
        initialCountry: OnboardingPhoneFixture.malaysia,
        intent: OnboardingAuthIntent.signIn,
        validate: OnboardingPhoneFixture.validate,
        initialInput: _number,
        session: session,
        send: (_) {
          calls++;
          return response.future;
        },
      );
      final pending = controller.submit();
      expect(await controller.submit(), isNull);
      if (renew) {
        session.replace(null);
      } else {
        controller.abandon();
      }
      response.complete(const SubmissionConfirmed(_request));
      expect(await pending, isNull);
      expect(calls, 1);
      expect(controller.input, isEmpty);
      expect(controller.confirmedRequest, isNull);
      expect(controller.canContinue, isFalse);
      controller.dispose();
      session.dispose();
    }
  });

  test('OTP verification and resend lose the old challenge, digits and eligibility on session replacement', () async {
    final session = ConfirmedSession();
    final verify = Completer<OtpVerificationOutcome>();
    final resend = Completer<OtpResendResult>();
    final a = OnboardingOtpController(
      challenge: _challenge('verify'),
      verify: (_, _) => verify.future,
      resend: (_) async => const OtpResendResult(SubmissionUncertain()),
      session: session,
      now: () => _time,
    );
    final b = OnboardingOtpController(
      challenge: _challenge('resend'),
      verify: (_, _) async => const OtpVerificationConfirmed(OtpNewCustomer()),
      resend: (_) => resend.future,
      session: session,
      now: () => _time,
    );
    addTearDown(() {
      a.dispose();
      b.dispose();
      session.dispose();
    });
    final verified = a.enterCode(_code);
    final resending = b.resend();
    session.replace('new-account');
    verify.complete(
      const OtpVerificationConfirmed(OtpReturningCustomer('old-account')),
    );
    resend.complete(OtpResendResult(SubmissionConfirmed(_challenge('late'))));
    expect(await verified, isNull);
    await resending;
    for (final controller in [a, b]) {
      expect(controller.activeChallenge, isNull);
      expect(controller.code, isEmpty);
      expect(controller.canEnter, isFalse);
      expect(controller.canResend, isFalse);
      expect(controller.resent, isFalse);
    }
  });

  test('profile timeout retains permitted inputs and reconciles once; previous session erases draft', () async {
    final session = ConfirmedSession();
    final fixture = OnboardingProfileFixture(
      scenario: ProfilePreviewScenario.timeout,
    );
    final controller = fixture.createController(
      verifiedChallengeId: 'fixture-proof',
      session: session,
    );
    addTearDown(() {
      controller.dispose();
      session.dispose();
    });
    final draft = controller.draft;
    expect(await controller.submit(), isNull);
    expect(controller.phase, SubmissionPhase.uncertain);
    expect(controller.draft, draft);
    expect(await controller.submit(), isNull);
    expect(fixture.saveCalls, 1);
    expect(
      (await controller.reconcile())?.accountId,
      OnboardingProfileFixture.accountId,
    );
    expect(fixture.reconcileCalls, 1);
    session.replace(null);
    expect(controller.draft, (name: '', email: ''));
    expect(controller.verifiedChallengeId, isNull);
    expect(controller.canSubmit, isFalse);
  });

  test('restricted funnel records only enum values even on retry, sensitive input and transport exceptions', () async {
    final events = <OnboardingFunnelEvent>[];
    final funnel = OnboardingFunnel(events.add);
    final phone = OnboardingPhoneFixture(
      intent: OnboardingAuthIntent.signIn,
      scenario: PhonePreviewScenario.retry,
      funnel: funnel,
    );
    addTearDown(phone.dispose);
    phone.controller.changeNumber('private-input');
    phone.controller.changeNumber(_number);
    await phone.controller.submit();
    await phone.controller.submit();
    final otp = OnboardingOtpFixture(
      request: _request,
      customer: const OtpReturningCustomer('sensitive-account'),
      scenario: OtpPreviewScenario.verifyTimeout,
    ).createController(funnel: funnel);
    addTearDown(otp.dispose);
    await otp.enterCode(_code);
    expect(otp.phase, OnboardingOtpPhase.unavailable);
    final session = ConfirmedSession();
    final profile = OnboardingProfileController(
      verifiedChallengeId: 'sensitive-proof',
      session: session,
      validate: OnboardingProfileFixture.validate,
      save: (_) async => throw TimeoutException(
        'sensitive email and authentication exception',
      ),
      reconcile: (_) async => const SubmissionUncertain(),
      initialDraft: (name: 'Sensitive Name', email: 'private@example.test'),
      funnel: funnel,
    );
    addTearDown(() {
      profile.dispose();
      session.dispose();
    });
    await profile.submit();
    expect(
      events.map((e) => e.action),
      containsAll(OnboardingFunnelAction.values),
    );
    expect(
      events.map((e) => e.status),
      contains(OnboardingFunnelStatus.uncertain),
    );
    expect(events.toString(), isNot(contains('private-input')));
    for (final secret in [
      _number,
      _code,
      'sensitive-account',
      'sensitive-proof',
      'Sensitive Name',
      'private@example.test',
      'authentication exception',
    ]) {
      expect(events.toString(), isNot(contains(secret)));
    }
  });

  testWidgets(
    'session replacement clears mounted phone editor before late response',
    (tester) async {
      final session = ConfirmedSession();
      final pending = Completer<SubmissionOutcome<PhoneVerificationRequest>>();
      final controller = OnboardingPhoneController(
        countries: const [OnboardingPhoneFixture.malaysia],
        initialCountry: OnboardingPhoneFixture.malaysia,
        intent: OnboardingAuthIntent.signIn,
        validate: OnboardingPhoneFixture.validate,
        initialInput: _number,
        session: session,
        send: (_) => pending.future,
      );
      addTearDown(() {
        controller.dispose();
        session.dispose();
      });
      var opened = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: BaterikuTheme.verifiedLight,
          home: OnboardingPhoneScreen(
            controller: controller,
            onClose: () {},
            openPolicy: (_, _) async {},
            openVerification: (_, _) async {
              opened++;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(BaterikuButton, 'Continue'));
      await tester.pump();
      session.replace(null);
      pending.complete(const SubmissionConfirmed(_request));
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text, isEmpty);
      expect(field.enabled, isFalse);
      expect(opened, 0);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'OTP editor stays native with autofill hint, recovery focus and clears recipient on replacement',
    (tester) async {
      final session = ConfirmedSession();
      final controller = OnboardingOtpFixture(
        request: _request,
        customer: const OtpReturningCustomer('fixture-a'),
        now: () => _time,
      ).createController(session: session);
      addTearDown(() {
        controller.dispose();
        session.dispose();
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: BaterikuTheme.verifiedLight,
          home: OnboardingOtpScreen(
            controller: controller,
            onBack: () {},
            onVerified: (_) async {},
          ),
        ),
      );
      await tester.pump();
      final field = find.byType(TextField);
      expect(
        tester.widget<TextField>(field).autofillHints,
        contains(AutofillHints.oneTimeCode),
      );
      await tester.enterText(field, OnboardingOtpFixture.incorrectCode);
      await tester.pump();
      await tester.pump();
      expect(find.text('Oops! That OTP is incorrect.'), findsOneWidget);
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
      session.replace(null);
      await tester.pumpAndSettle();
      expect(find.textContaining(_number, findRichText: true), findsNothing);
      expect(find.byType(TextField), findsNothing);
      expect(controller.activeChallenge, isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'ONB-09 launcher exposes scenarios and real sign-out / stale reply controls',
    (tester) async {
      await tester.pumpWidget(const OnboardingPreviewApp(startSessionQa: true));
      await tester.pumpAndSettle();
      expect(find.text('ONB-09 · Session and Accessibility'), findsWidgets);
      await tester.tap(
        find.widgetWithText(BaterikuButton, 'Customer A signs out'),
      );
      await tester.pumpAndSettle();
      expect(find.byType(OnboardingSessionPreview), findsOneWidget);
      expect(find.text('vehicles: A · vehicles fixture'), findsOneWidget);
      await tester.tap(
        find.widgetWithText(BaterikuButton, 'Sign out Customer A / B'),
      );
      await tester.pumpAndSettle();
      expect(find.text('vehicles: Cleared'), findsOneWidget);
      expect(find.text('orders: Cleared'), findsOneWidget);
      expect(find.text('points: Cleared'), findsOneWidget);
      expect(find.text('notifications: Cleared'), findsOneWidget);
      await tester.tap(
        find.widgetWithText(BaterikuButton, 'Sign in as Customer B'),
      );
      await tester.pumpAndSettle();
      expect(find.byType(OnboardingPhoneScreen), findsOneWidget);
      await tester.enterText(find.byType(TextField), _number);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(BaterikuButton, 'Continue'));
      await tester.pumpAndSettle();
      expect(find.byType(OnboardingOtpScreen), findsOneWidget);
      await tester.enterText(find.byType(TextField), _code);
      await tester.pumpAndSettle();
      // Wait for both nested routes' reverse transitions, including the
      // phone editor's retained-focus handoff.
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('Session: Customer B'), findsOneWidget);
      expect(find.text('vehicles: B · vehicles fixture'), findsOneWidget);
      expect(find.textContaining('A · vehicles fixture'), findsNothing);
    },
  );

  testWidgets(
    'independent compact and enlarged QA uses real profile with retained error recovery',
    (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: BaterikuTheme.verifiedLight,
          home: const OnboardingQualityPreview(
            scenario: OnboardingQualityScenario.enlarged,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('2.0x'), findsOneWidget);
      await tester.tap(find.text('Compact layout'));
      await tester.pumpAndSettle();
      final action = find.widgetWithText(
        BaterikuButton,
        'Invalid email and correction',
      );
      await tester.scrollUntilVisible(action, 200);
      await tester.ensureVisible(action);
      await tester.tap(action);
      await tester.pumpAndSettle();
      expect(find.byType(OnboardingOtpScreen), findsOneWidget);
      await tester.enterText(find.byType(TextField), _code);
      await tester.pumpAndSettle();
      expect(find.byType(OnboardingProfileScreen), findsOneWidget);
      expect(
        MediaQuery.textScalerOf(
          tester.element(find.byType(OnboardingProfileScreen)),
        ).scale(10),
        20,
      );
      expect(
        MediaQuery.sizeOf(tester.element(find.byType(OnboardingProfileScreen)))
            .width,
        360,
      );
      expect(find.text('Enter a valid email address.'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );
}
