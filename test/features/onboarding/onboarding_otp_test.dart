import 'dart:async';

import 'package:bateriku_ui/app/navigation/app_navigation_controller.dart';
import 'package:bateriku_ui/app/navigation/app_route.dart';
import 'package:bateriku_ui/app/state/confirmed_session.dart';
import 'package:bateriku_ui/app/state/screen_data.dart';
import 'package:bateriku_ui/app/state/submission_state.dart';
import 'package:bateriku_ui/design_system/theme/bateriku_theme.dart';
import 'package:bateriku_ui/design_system/tokens/bateriku_tokens.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_button.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_text_link.dart';
import 'package:bateriku_ui/features/onboarding/screens/onboarding_otp_screen.dart';
import 'package:bateriku_ui/features/onboarding/state/onboarding_entry_controller.dart';
import 'package:bateriku_ui/features/onboarding/state/onboarding_otp_controller.dart';
import 'package:bateriku_ui/features/onboarding/widgets/onboarding_otp_input.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_otp_preview.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_phone_preview.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_preview_app.dart';
import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const request = (
  countryId: 'MY',
  dialCode: '+60',
  nationalNumber: OnboardingPhoneFixture.sampleNumber,
  intent: OnboardingAuthIntent.signIn,
);

void main() {
  final initialTime = DateTime(2026, 12, 18);
  OnboardingOtpFixture fixture({
    OtpVerifiedCustomer customer = const OtpNewCustomer(),
    OtpPreviewScenario scenario = OtpPreviewScenario.standard,
    DateTime Function()? now,
  }) => OnboardingOtpFixture(
    request: request,
    customer: customer,
    scenario: scenario,
    now: now,
  );

  test('partial, nonnumeric and duplicate codes never submit; confirmed outcome routes once', () async {
    final pending = Completer<OtpVerificationOutcome>();
    var calls = 0;
    final controller = OnboardingOtpController(
      challenge: OnboardingOtpChallenge(
        id: 'fixture-1',
        request: request,
        codeLength: 6,
        resendAvailableAt: initialTime,
      ),
      verify: (_, _) {
        calls++;
        return pending.future;
      },
      resend: (_) async => const OtpResendResult(SubmissionUncertain()),
      now: () => initialTime,
    );
    addTearDown(controller.dispose);
    expect(await controller.enterCode('96'), isNull);
    expect(await controller.enterCode('letters'), isNull);
    expect(calls, 0);
    final result = controller.enterCode(OnboardingOtpFixture.sampleCode);
    expect(controller.phase, OnboardingOtpPhase.verifying);
    expect(controller.canEnter, isFalse);
    expect(controller.canResend, isFalse);
    expect(await controller.enterCode(OnboardingOtpFixture.sampleCode), isNull);
    expect(calls, 1);
    pending.complete(
      const OtpVerificationConfirmed(OtpReturningCustomer('fixture-account')),
    );
    expect(await result, isA<OtpReturningCustomer>());
    expect(controller.code, isEmpty);
    expect(await controller.enterCode('000000'), isNull);
    expect(calls, 1);
  });

  test(
    'incorrect code retains draft, another code clears it and can verify',
    () async {
      final provider = fixture();
      final controller = provider.createController();
      addTearDown(controller.dispose);
      expect(
        await controller.enterCode(OnboardingOtpFixture.incorrectCode),
        isNull,
      );
      expect(controller.phase, OnboardingOtpPhase.incorrect);
      expect(controller.code, OnboardingOtpFixture.incorrectCode);
      controller.tryAnotherCode();
      expect(controller.code, isEmpty);
      expect(
        await controller.enterCode(OnboardingOtpFixture.sampleCode),
        isA<OtpNewCustomer>(),
      );
      expect(provider.verifyCalls, 2);
    },
  );

  test('resend eligibility uses supplied time and acknowledgment, not inferred expiry', () async {
    var now = initialTime;
    final provider = fixture(now: () => now);
    final controller = provider.createController();
    addTearDown(controller.dispose);
    expect(controller.resendSeconds, 5);
    await controller.resend();
    expect(provider.resendCalls, 0);
    now = now.add(const Duration(seconds: 5));
    expect(controller.canResend, isTrue);
    expect(controller.canEnter, isTrue);
    final previous = controller.challenge.id;
    await controller.resend();
    expect(controller.resent, isTrue);
    expect(controller.challenge.id, isNot(previous));
    expect(controller.challenge.request, request);
    expect(controller.resendSeconds, 5);
    expect(provider.resendCalls, 1);
  });

  test('expired response recovers through a confirmed resend; locked fixture stays blocked', () async {
    final provider = fixture(now: () => initialTime);
    final controller = provider.createController();
    addTearDown(controller.dispose);
    await controller.enterCode(OnboardingOtpFixture.expiredCode);
    expect(controller.phase, OnboardingOtpPhase.expired);
    expect(controller.canEnter, isFalse);
    expect(controller.canResend, isTrue);
    await controller.resend();
    expect(controller.phase, OnboardingOtpPhase.entry);
    expect(controller.resent, isTrue);
    final locked = fixture(scenario: OtpPreviewScenario.locked)
        .createController();
    addTearDown(locked.dispose);
    expect(locked.canResend, isFalse);
    expect(locked.canEnter, isFalse);
  });

  test(
    'resend rejects mismatched destination and protects repeated requests',
    () async {
      final pending = Completer<OtpResendResult>();
      var calls = 0;
      final controller = OnboardingOtpController(
        challenge: OnboardingOtpChallenge(
          id: 'fixture-1',
          request: request,
          codeLength: 6,
          resendAvailableAt: initialTime,
        ),
        verify: (_, _) async =>
            const OtpVerificationConfirmed(OtpNewCustomer()),
        resend: (_) {
          calls++;
          return pending.future;
        },
        now: () => initialTime,
      );
      addTearDown(controller.dispose);
      final resend = controller.resend();
      expect(controller.phase, OnboardingOtpPhase.resending);
      await controller.resend();
      expect(calls, 1);
      pending.complete(
        OtpResendResult(
          SubmissionConfirmed(
            OnboardingOtpChallenge(
              id: 'fixture-2',
              request: (
                countryId: 'MY',
                dialCode: '+60',
                nationalNumber: 'different-fixture',
                intent: OnboardingAuthIntent.signIn,
              ),
              codeLength: 6,
              resendAvailableAt: initialTime,
            ),
          ),
        ),
      );
      await resend;
      expect(controller.phase, OnboardingOtpPhase.unavailable);
      expect(controller.challenge.request, request);
      expect(controller.canEnter, isFalse);
    },
  );

  test(
    'late verification reply after disposal cannot route a customer',
    () async {
      final pending = Completer<OtpVerificationOutcome>();
      final controller = OnboardingOtpController(
        challenge: OnboardingOtpChallenge(
          id: 'fixture-1',
          request: request,
          codeLength: 6,
          resendAvailableAt: initialTime,
        ),
        verify: (_, _) => pending.future,
        resend: (_) async => const OtpResendResult(SubmissionUncertain()),
      );
      final result = controller.enterCode(OnboardingOtpFixture.sampleCode);
      controller.dispose();
      pending.complete(
        const OtpVerificationConfirmed(OtpReturningCustomer('fixture-account')),
      );
      expect(await result, isNull);
    },
  );

  test(
    'returning customer resumes exact protected draft through shared contracts',
    () async {
      final session = ConfirmedSession();
      final navigation = AppNavigationController(
        accessPolicy: (_) => RouteAccess.signInRequired,
        resolveRecord: (_, _) async => RecordAccess.authorized,
      );
      final entry = OnboardingEntryController(
        readSession: () async =>
            const ReadValue(SignedOutSession(showWalkthrough: false)),
        session: session,
        navigation: navigation,
      );
      addTearDown(() {
        entry.dispose();
        navigation.dispose();
        session.dispose();
      });
      await entry.start();
      const target = AppRoute.batteryPurchase((
        draftId: 'fixture-draft',
        vehicleId: 'fixture-vehicle',
      ));
      expect(await navigation.open(target), NavigationOutcome.signInRequired);
      await entry.completeReturningSignIn(
        'fixture-account',
        attempt: entry.activeAttempt!,
      );
      expect(navigation.current.route, target);
      expect(session.accountId, 'fixture-account');
      expect(entry.phase, OnboardingEntryPhase.signedInHome);
    },
  );

  final editor = find.byKey(const ValueKey('onboarding-otp-editor'));

  Future<void> openScreen(
    WidgetTester tester,
    OnboardingOtpController controller, {
    Future<void> Function(OtpVerifiedCustomer)? onVerified,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: BaterikuTheme.verifiedLight,
        home: OnboardingOtpScreen(
          controller: controller,
          onBack: () {},
          onVerified: onVerified ?? (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'native one-time-code editor receives actual coordinate taps, digits, deletion and paste',
    (tester) async {
      final provider = fixture(now: () => initialTime);
      final controller = provider.createController();
      addTearDown(controller.dispose);
      OtpVerifiedCustomer? customer;
      await openScreen(
        tester,
        controller,
        onVerified: (value) async {
          customer = value;
        },
      );
      final field = tester.widget<TextField>(editor);
      expect(field.autofillHints, contains(AutofillHints.oneTimeCode));
      expect(field.keyboardType, TextInputType.number);
      expect(field.cursorColor, BaterikuSemanticColors.surfaceAssistance);
      await tester.tapAt(tester.getCenter(editor));
      expect(tester.testTextInput.isVisible, isTrue);
      tester.testTextInput.enterText('96');
      await tester.pump();
      expect(controller.code, '96');
      expect(provider.verifyCalls, 0);
      tester.testTextInput.enterText('9');
      await tester.pump();
      expect(controller.code, '9');
      // The native editor accepts a complete code from platform paste/autofill.
      tester.testTextInput.enterText(OnboardingOtpFixture.sampleCode);
      await tester.pumpAndSettle();
      expect(customer, isA<OtpNewCustomer>());
      expect(provider.verifyCalls, 1);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'incorrect code shows shared error and retry restores focus; compact enlarged text scrolls',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 279);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final controller = fixture(now: () => initialTime).createController();
      addTearDown(controller.dispose);
      await openScreen(tester, controller);
      await tester.ensureVisible(editor);
      await tester.tap(editor);
      tester.testTextInput.enterText(OnboardingOtpFixture.incorrectCode);
      await tester.pumpAndSettle();
      expect(find.text('Oops! That OTP is incorrect.'), findsOneWidget);
      expect(
        tester
            .widget<OnboardingOtpInput>(find.byType(OnboardingOtpInput))
            .compact,
        isTrue,
      );
      final retry = find.widgetWithText(BaterikuButton, 'Try another code');
      await tester.ensureVisible(retry);
      await tester.pumpAndSettle();
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(controller.code, isEmpty);
      expect(tester.widget<TextField>(editor).focusNode!.hasFocus, isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'resend changes to an acknowledged success banner and restores entry',
    (tester) async {
      var now = initialTime;
      final controller = fixture(now: () => now).createController();
      addTearDown(controller.dispose);
      await openScreen(tester, controller);
      expect(find.text('Resend code in 00:05'), findsOneWidget);
      now = now.add(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(BaterikuTextLink, 'Resend code now'),
      );
      await tester.pumpAndSettle();
      expect(find.text('OTP resent successfully'), findsOneWidget);
      expect(find.text('Resend code in 00:05'), findsOneWidget);
      expect(tester.widget<TextField>(editor).focusNode!.hasFocus, isTrue);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'fixture loading blocks editing, resend and duplicate verification',
    (tester) async {
      final provider = fixture(
        scenario: OtpPreviewScenario.verifyLoading,
        now: () => initialTime,
      );
      final controller = provider.createController();
      await openScreen(tester, controller);
      await tester.tap(editor);
      tester.testTextInput.enterText(OnboardingOtpFixture.sampleCode);
      await tester.pumpAndSettle();
      expect(find.text('Verifying code…'), findsOneWidget);
      expect(tester.widget<TextField>(editor).enabled, isFalse);
      expect(controller.canResend, isFalse);
      expect(provider.verifyCalls, 1);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      provider.cancelPending();
    },
  );

  testWidgets(
    'expired recovery presents the selected number and sends a new code',
    (tester) async {
      final controller = fixture(
        scenario: OtpPreviewScenario.expired,
        now: () => initialTime,
      ).createController();
      addTearDown(controller.dispose);
      await openScreen(tester, controller);
      expect(find.text('Code expired'), findsOneWidget);
      expect(find.text('+60 1112345678'), findsOneWidget);
      await tester.tap(find.widgetWithText(BaterikuButton, 'Send a new code'));
      await tester.pumpAndSettle();
      expect(editor, findsOneWidget);
      expect(find.text('OTP resent successfully'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'actual Welcome sign-in phone flow routes verified returning customer to Home',
    (tester) async {
      await tester.pumpWidget(const OnboardingPreviewApp());
      final guest = find.widgetWithText(BaterikuButton, 'Returning guest');
      await tester.scrollUntilVisible(guest, 220);
      await tester.ensureVisible(guest);
      await tester.pumpAndSettle();
      await tester.tap(guest);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(BaterikuButton, 'Sign in'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField),
        OnboardingPhoneFixture.sampleNumber,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(BaterikuButton, 'Continue'));
      await tester.pumpAndSettle();
      await tester.enterText(editor, OnboardingOtpFixture.sampleCode);
      await tester.pumpAndSettle();
      expect(find.text('You’re signed in'), findsOneWidget);
      await tester.tap(find.widgetWithText(BaterikuButton, 'Continue to Home'));
      await tester.pumpAndSettle();
      expect(find.text('Signed-in Home handoff'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('native paste action accepts the complete synthetic OTP', (
    tester,
  ) async {
    final provider = fixture(now: () => initialTime);
    final controller = provider.createController();
    addTearDown(controller.dispose);
    OtpVerifiedCustomer? customer;
    await openScreen(
      tester,
      controller,
      onVerified: (value) async {
        customer = value;
      },
    );
    await tester.tap(editor);
    await tester.pumpAndSettle();
    final editable = tester.state<EditableTextState>(
      find.descendant(of: editor, matching: find.byType(EditableText)),
    );
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => switch (call.method) {
        'Clipboard.getData' => {'text': OnboardingOtpFixture.sampleCode},
        'Clipboard.hasStrings' => {'value': true},
        _ => null,
      },
    );
    final paste = editable.pasteText(SelectionChangedCause.toolbar);
    await tester.pump();
    await paste;
    await tester.pumpAndSettle();
    expect(customer, isA<OtpNewCustomer>());
    expect(provider.verifyCalls, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'direct phone success handoff keeps underlying phone keyboard closed',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: BaterikuTheme.verifiedLight,
          home: const OnboardingPhonePreview(
            intent: OnboardingAuthIntent.signIn,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField),
        OnboardingPhoneFixture.sampleNumber,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(BaterikuButton, 'Continue'));
      await tester.pumpAndSettle();
      await tester.enterText(editor, OnboardingOtpFixture.sampleCode);
      await tester.pumpAndSettle();
      expect(find.text('You’re signed in'), findsOneWidget);
      await tester.tap(find.widgetWithText(BaterikuButton, 'Continue to Home'));
      await tester.pumpAndSettle();
      expect(find.text('Signed-in Home handoff'), findsOneWidget);
      expect(tester.testTextInput.isVisible, isFalse);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'new customer and protected route fixtures reach distinct handoffs',
    (tester) async {
      for (final returning in [false, true]) {
        final provider = fixture(
          customer: returning
              ? const OtpReturningCustomer('fixture-account')
              : const OtpNewCustomer(),
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: BaterikuTheme.verifiedLight,
            home: OnboardingOtpPreview(
              key: ValueKey(returning),
              fixture: provider,
              protectedDestination: returning
                  ? const AppRoute.batteryPurchase((
                      draftId: 'fixture-draft',
                      vehicleId: 'fixture-vehicle',
                    ))
                  : null,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.enterText(editor, OnboardingOtpFixture.sampleCode);
        await tester.pumpAndSettle();
        expect(
          find.text(
            returning
                ? 'Protected destination handoff'
                : 'Let’s complete your profile',
          ),
          findsOneWidget,
        );
        if (returning) {
          expect(find.textContaining('fixture-draft'), findsOneWidget);
        }
        await tester.pumpWidget(const SizedBox());
      }
    },
  );
}
