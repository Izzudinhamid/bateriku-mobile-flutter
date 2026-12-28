import 'dart:async';

import 'package:bateriku_ui/app/state/submission_state.dart';
import 'package:bateriku_ui/design_system/theme/bateriku_theme.dart';
import 'package:bateriku_ui/design_system/tokens/bateriku_tokens.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_button.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_feedback.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_text_link.dart';
import 'package:bateriku_ui/features/onboarding/screens/onboarding_otp_screen.dart';
import 'package:bateriku_ui/features/onboarding/state/onboarding_entry_controller.dart';
import 'package:bateriku_ui/features/onboarding/state/onboarding_otp_controller.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_otp_preview.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_phone_preview.dart';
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
  final editor = find.byKey(const ValueKey('onboarding-otp-editor'));
  OnboardingOtpChallenge challenge(String id, {DateTime? availableAt}) =>
      OnboardingOtpChallenge(
        id: id,
        request: request,
        codeLength: 6,
        resendAvailableAt: availableAt ?? initialTime,
      );

  Future<void> showScreen(
    WidgetTester tester,
    OnboardingOtpController controller,
  ) async {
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
    await tester.pumpAndSettle();
  }

  Finder recoveryAction(String label) => find.byWidgetPredicate(
    (widget) => widget is BaterikuButton && widget.label == label,
  );

  void expectFooterLayout(WidgetTester tester, String primaryLabel) {
    final banner = tester.getRect(find.byType(BaterikuFeedbackBanner));
    final primary = tester.getRect(recoveryAction(primaryLabel));
    final secondary = tester.getRect(recoveryAction('Change phone number'));
    expect(primary.top - banner.bottom, BaterikuSpace.space16);
    expect(secondary.top - primary.bottom, BaterikuSpace.space16);
    expect(banner.left, primary.left);
    expect(banner.right, primary.right);
    expect(secondary.left, primary.left);
    expect(secondary.right, primary.right);
  }

  void expectRecoveryLayout(WidgetTester tester, String primaryLabel) {
    expect(
      tester.getBottomLeft(find.text('Verify OTP')).dy,
      lessThan(tester.getTopLeft(find.text('Phone number')).dy),
    );
    expect(
      tester.getBottomLeft(find.text('+60 1112345678')).dy,
      lessThan(tester.getTopLeft(find.byType(BaterikuFeedbackBanner)).dy),
    );
    expectFooterLayout(tester, primaryLabel);
  }

  test('retryable send failure replaces eligibility and never acknowledges failure', () async {
    var now = initialTime;
    final fixture = OnboardingOtpFixture(
      request: request,
      customer: const OtpReturningCustomer('fixture-account'),
      scenario: OtpPreviewScenario.resendRetry,
      now: () => now,
    );
    final controller = fixture.createController();
    addTearDown(controller.dispose);
    final firstId = controller.challenge.id;
    await controller.resend();
    expect(controller.phase, OnboardingOtpPhase.deliveryFailed);
    expect(controller.resent, isFalse);
    expect(controller.challenge.id, firstId);
    expect(controller.resendSeconds, 5);
    expect(controller.canResend, isFalse);
    await controller.resend();
    expect(fixture.resendCalls, 1);
    now = now.add(OnboardingOtpFixture.countdown);
    await controller.resend();
    expect(controller.resent, isTrue);
    expect(controller.challenge.id, isNot(firstId));
    expect(controller.challenge.request, request);
    expect(fixture.resendCalls, 2);
  });

  test('timed lockout enables only provider-authorized resend, not old-code verification', () async {
    var now = initialTime;
    final fixture = OnboardingOtpFixture(
      request: request,
      customer: const OtpNewCustomer(),
      now: () => now,
    );
    final controller = fixture.createController();
    addTearDown(controller.dispose);
    await controller.enterCode(OnboardingOtpFixture.lockedCode);
    expect(controller.phase, OnboardingOtpPhase.locked);
    expect(controller.code, isEmpty);
    expect(controller.canEnter, isFalse);
    expect(controller.canResend, isFalse);
    await controller.enterCode(OnboardingOtpFixture.sampleCode);
    expect(fixture.verifyCalls, 1);
    now = now.add(OnboardingOtpFixture.countdown);
    expect(controller.canResend, isTrue);
    expect(controller.canEnter, isFalse);
    await controller.resend();
    expect(controller.phase, OnboardingOtpPhase.entry);
    expect(controller.canEnter, isTrue);
    expect(controller.resent, isTrue);
    expect(
      await controller.enterCode(OnboardingOtpFixture.sampleCode),
      isA<OtpNewCustomer>(),
    );
  });

  test('retry outcome without provider timing and indefinite lockout remain blocked', () async {
    final controller = OnboardingOtpController(
      challenge: challenge('fixture-1'),
      verify: (_, _) async => const OtpVerificationConfirmed(OtpNewCustomer()),
      resend: (_) async => const OtpResendResult(SubmissionRetryAllowed()),
      now: () => initialTime,
    );
    addTearDown(controller.dispose);
    await controller.resend();
    expect(controller.phase, OnboardingOtpPhase.deliveryFailed);
    expect(controller.canResend, isFalse);
    expect(controller.resendSeconds, isNull);
    expect(controller.resent, isFalse);
    final locked = OnboardingOtpFixture(
      request: request,
      customer: const OtpNewCustomer(),
      scenario: OtpPreviewScenario.lockedUnavailable,
      now: () => initialTime.add(const Duration(days: 1)),
    ).createController();
    addTearDown(locked.dispose);
    expect(locked.canResend, isFalse);
    expect(locked.canEnter, isFalse);
  });

  test(
    'lockout returned by resend respects supplied time and acknowledgement',
    () async {
      var now = initialTime;
      var calls = 0;
      final controller = OnboardingOtpController(
        challenge: challenge('fixture-1'),
        verify: (_, _) async =>
            const OtpVerificationConfirmed(OtpNewCustomer()),
        resend: (_) async {
          calls++;
          if (calls == 1) {
            return OtpResendResult(
              const SubmissionRetryAllowed(),
              recoveryPhase: OnboardingOtpPhase.locked,
              retryAvailableAt: now.add(const Duration(seconds: 7)),
            );
          }
          return OtpResendResult(SubmissionConfirmed(challenge('fixture-2')));
        },
        now: () => now,
      );
      addTearDown(controller.dispose);
      await controller.resend();
      expect(controller.phase, OnboardingOtpPhase.locked);
      expect(controller.resent, isFalse);
      expect(controller.resendSeconds, 7);
      await controller.resend();
      expect(calls, 1);
      now = now.add(const Duration(seconds: 7));
      await controller.resend();
      expect(controller.resent, isTrue);
      expect(calls, 2);
    },
  );

  test(
    'previously accepted challenge identity is rejected on a later resend',
    () async {
      var calls = 0;
      final controller = OnboardingOtpController(
        challenge: challenge('fixture-1'),
        verify: (_, _) async =>
            const OtpVerificationConfirmed(OtpNewCustomer()),
        resend: (_) async {
          calls++;
          return OtpResendResult(
            SubmissionConfirmed(
              challenge(calls == 1 ? 'fixture-2' : 'fixture-1'),
            ),
          );
        },
        now: () => initialTime,
      );
      addTearDown(controller.dispose);
      await controller.resend();
      expect(controller.challenge.id, 'fixture-2');
      await controller.resend();
      expect(controller.phase, OnboardingOtpPhase.unavailable);
      expect(controller.challenge.id, 'fixture-2');
      expect(controller.resent, isFalse);
      expect(controller.canResend, isFalse);
    },
  );

  test('abandoning route before disposal rejects late verification and resend replies', () async {
    final verification = Completer<OtpVerificationOutcome>();
    final resend = Completer<OtpResendResult>();
    final first = OnboardingOtpController(
      challenge: challenge('old-destination'),
      verify: (_, _) => verification.future,
      resend: (_) async => const OtpResendResult(SubmissionUncertain()),
      now: () => initialTime,
    );
    final second = OnboardingOtpController(
      challenge: challenge('old-challenge'),
      verify: (_, _) async => const OtpVerificationConfirmed(OtpNewCustomer()),
      resend: (_) => resend.future,
      now: () => initialTime,
    );
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    final verifying = first.enterCode(OnboardingOtpFixture.sampleCode);
    final resending = second.resend();
    first.abandon();
    second.abandon();
    verification.complete(
      const OtpVerificationConfirmed(OtpReturningCustomer('old-account')),
    );
    resend.complete(
      OtpResendResult(SubmissionConfirmed(challenge('late-response'))),
    );
    expect(await verifying, isNull);
    await resending;
    expect(first.canEnter, isFalse);
    expect(first.code, isEmpty);
    expect(second.resent, isFalse);
    expect(second.activeChallenge, isNull);
    expect(second.canResend, isFalse);
  });

  test('reopening abandoned pending fixture does not issue a second uncertain request', () async {
    var now = initialTime;
    final fixture = OnboardingOtpFixture(
      request: request,
      customer: const OtpNewCustomer(),
      scenario: OtpPreviewScenario.resendLoading,
      now: () => now,
    );
    final old = fixture.createController();
    now = now.add(OnboardingOtpFixture.countdown);
    final pending = old.resend();
    expect(fixture.resendCalls, 1);
    old.abandon();
    fixture.cancelPending();
    await pending;
    old.dispose();
    final reopened = fixture.createController();
    addTearDown(reopened.dispose);
    expect(reopened.phase, OnboardingOtpPhase.unavailable);
    expect(reopened.canEnter, isFalse);
    expect(reopened.canResend, isFalse);
    await reopened.resend();
    expect(fixture.resendCalls, 1);
  });

  testWidgets(
    'direct resend-confirmed preview displays an actual acknowledged challenge',
    (tester) async {
      final fixture = OnboardingOtpFixture(
        request: request,
        customer: const OtpNewCustomer(),
        scenario: OtpPreviewScenario.resendConfirmed,
        now: () => initialTime,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: BaterikuTheme.verifiedLight,
          home: OnboardingOtpPreview(fixture: fixture),
        ),
      );
      await tester.pumpAndSettle();
      expect(fixture.resendCalls, 1);
      expect(find.text('OTP resent successfully'), findsOneWidget);
      expect(find.text('Resend code in 00:05'), findsOneWidget);
      expect(tester.widget<TextField>(editor).enabled, isTrue);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'delivery failure remains visible while retry is pending, then shows acknowledged success',
    (tester) async {
      final pending = Completer<OtpResendResult>();
      var calls = 0;
      final controller = OnboardingOtpController(
        challenge: OnboardingOtpChallenge(
          id: 'fixture-1',
          request: request,
          codeLength: 6,
          resendAvailableAt: initialTime,
          initialPhase: OnboardingOtpPhase.deliveryFailed,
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
      final semantics = tester.ensureSemantics();
      await showScreen(tester, controller);
      expect(
        find.bySemanticsLabel(RegExp('Couldn’t send the code')),
        findsOneWidget,
      );
      expect(find.text('+60 1112345678'), findsOneWidget);
      final retry = recoveryAction('Try again');
      expectRecoveryLayout(tester, 'Try again');
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expectRecoveryLayout(tester, 'Try again');
      expect(find.text('OTP resent successfully'), findsNothing);
      expect(controller.isBusy, isTrue);
      final change = tester.widget<BaterikuButton>(
        find.widgetWithText(BaterikuButton, 'Change phone number'),
      );
      expect(change.onPressed, isNull);
      await controller.resend();
      expect(calls, 1);
      pending.complete(
        OtpResendResult(SubmissionConfirmed(challenge('fixture-2'))),
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('OTP resent successfully'), findsOneWidget);
      expect(tester.widget<TextField>(editor).focusNode!.hasFocus, isTrue);
      await tester.pumpWidget(const SizedBox());
      semantics.dispose();
    },
  );

  testWidgets(
    'lockout displays next eligible action and re-enables entry only after new code',
    (tester) async {
      var now = initialTime;
      final controller = OnboardingOtpFixture(
        request: request,
        customer: const OtpNewCustomer(),
        scenario: OtpPreviewScenario.locked,
        now: () => now,
      ).createController();
      addTearDown(controller.dispose);
      await showScreen(tester, controller);
      expect(find.text('Resend unavailable'), findsOneWidget);
      expect(find.text('Please try again in 00:05.'), findsOneWidget);
      expect(tester.widget<TextField>(editor).enabled, isFalse);
      expectRecoveryLayout(tester, 'Resend code now');
      final resend = recoveryAction('Resend code now');
      expect(tester.widget<BaterikuButton>(resend).onPressed, isNull);
      now = now.add(OnboardingOtpFixture.countdown);
      await tester.pump(OnboardingOtpFixture.countdown);
      await tester.pumpAndSettle();
      expect(
        find.text('Request a new code to verify your phone number.'),
        findsOneWidget,
      );
      expect(tester.widget<TextField>(editor).enabled, isFalse);
      expectRecoveryLayout(tester, 'Resend code now');
      expect(tester.widget<BaterikuButton>(resend).onPressed, isNotNull);
      await tester.tap(resend);
      await tester.pumpAndSettle();
      expect(find.text('OTP resent successfully'), findsOneWidget);
      expect(tester.widget<TextField>(editor).enabled, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'a failed resend moves into bottom recovery and acknowledges only the subsequent successful retry',
    (tester) async {
      var now = initialTime;
      final fixture = OnboardingOtpFixture(
        request: request,
        customer: const OtpNewCustomer(),
        scenario: OtpPreviewScenario.resendRetry,
        now: () => now,
      );
      final controller = fixture.createController();
      addTearDown(controller.dispose);
      await showScreen(tester, controller);
      await tester.tap(
        find.widgetWithText(BaterikuTextLink, 'Resend code now'),
      );
      await tester.pumpAndSettle();
      expectRecoveryLayout(tester, 'Try again');
      expect(find.text('Resend code in 00:05'), findsOneWidget);
      final retry = recoveryAction('Try again');
      expect(tester.widget<BaterikuButton>(retry).onPressed, isNull);
      expect(find.text('OTP resent successfully'), findsNothing);
      now = now.add(OnboardingOtpFixture.countdown);
      await tester.pump(OnboardingOtpFixture.countdown);
      await tester.pumpAndSettle();
      expectRecoveryLayout(tester, 'Try again');
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(fixture.resendCalls, 2);
      expect(find.text('OTP resent successfully'), findsOneWidget);
      expect(tester.widget<TextField>(editor).enabled, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final intent in OnboardingAuthIntent.values) {
    testWidgets(
      '${intent.name} corrected number starts a new challenge and preserves draft on Back',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: BaterikuTheme.verifiedLight,
            home: OnboardingPhonePreview(
              intent: intent,
              scenario: PhonePreviewScenario.correctedNumber,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(BaterikuButton, 'Continue'));
        await tester.pumpAndSettle();
        final oldController = tester
            .widget<OnboardingOtpScreen>(find.byType(OnboardingOtpScreen))
            .controller;
        final oldId = oldController.challenge.id;
        expect(find.text('Code expired'), findsOneWidget);
        await tester.tap(
          find.widgetWithText(BaterikuButton, 'Change phone number'),
        );
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller!.text,
          OnboardingPhoneFixture.sampleNumber,
        );
        expect(tester.testTextInput.isVisible, isTrue);
        await tester.enterText(
          find.byType(TextField),
          OnboardingPhoneFixture.correctedNumber,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(BaterikuButton, 'Continue'));
        await tester.pumpAndSettle();
        final current = tester
            .widget<OnboardingOtpScreen>(find.byType(OnboardingOtpScreen))
            .controller;
        expect(current.challenge.id, isNot(oldId));
        expect(
          current.challenge.request.nationalNumber,
          OnboardingPhoneFixture.correctedNumber,
        );
        expect(current.challenge.request.intent, intent);
        expect(
          find.textContaining(
            '+60 ${OnboardingPhoneFixture.correctedNumber}',
            findRichText: true,
          ),
          findsOneWidget,
        );
        await tester.enterText(editor, OnboardingOtpFixture.sampleCode);
        await tester.pumpAndSettle();
        expect(
          find.text(
            intent == OnboardingAuthIntent.signIn
                ? 'You’re signed in'
                : 'Let’s complete your profile',
          ),
          findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  for (final (phase, primaryLabel, errorTitle) in [
    (OnboardingOtpPhase.deliveryFailed, 'Try again', 'Couldn’t send the code'),
    (OnboardingOtpPhase.expired, 'Send a new code', 'Code expired'),
    (
      OnboardingOtpPhase.locked,
      'Resend code now',
      'You’ve reached the maximum OTP attempts.',
    ),
    (OnboardingOtpPhase.unavailable, 'Try again', 'Unable to verify the code'),
  ]) {
    OnboardingOtpController recoveryController() => OnboardingOtpController(
      challenge: OnboardingOtpChallenge(
        id: 'fixture-recovery',
        request: request,
        codeLength: 6,
        resendAvailableAt:
            phase == OnboardingOtpPhase.locked ||
                phase == OnboardingOtpPhase.unavailable
            ? null
            : initialTime,
        initialPhase: phase,
      ),
      verify: (_, _) async => const OtpVerificationConfirmed(OtpNewCustomer()),
      resend: (_) async => const OtpResendResult(SubmissionUncertain()),
      now: () => initialTime,
    );

    testWidgets(
      '${phase.name} bottom banner aligns with actions and preserves safe area',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1;
        tester.view.padding = const FakeViewPadding(top: 44, bottom: 34);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPadding);
        final semantics = tester.ensureSemantics();
        final controller = recoveryController();
        addTearDown(controller.dispose);
        await showScreen(tester, controller);
        expectRecoveryLayout(tester, primaryLabel);
        expect(
          tester.getBottomLeft(recoveryAction('Change phone number')).dy,
          750,
        );
        expect(
          tester.getTopLeft(find.byType(BaterikuFeedbackBanner)).dx,
          BaterikuComponentSizes.footerHorizontalInset,
        );
        expect(
          find.bySemanticsLabel(RegExp(RegExp.escape(errorTitle))),
          findsOneWidget,
        );
        final banner = tester.widget<BaterikuFeedbackBanner>(
          find.byType(BaterikuFeedbackBanner),
        );
        expect(banner.liveRegion, isTrue);
        expect(banner.tone, BaterikuBannerTone.negative);
        expect(
          tester
                  .widget<BaterikuButton>(recoveryAction(primaryLabel))
                  .onPressed !=
              null,
          controller.canResend,
        );
        await tester.pumpWidget(const SizedBox());
        semantics.dispose();
      },
    );

    testWidgets(
      '${phase.name} compact enlarged-text recovery scrolls above keyboard',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1;
        tester.view.padding = const FakeViewPadding(top: 44);
        tester.view.viewInsets = const FakeViewPadding(bottom: 279);
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPadding);
        addTearDown(tester.view.resetViewInsets);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final controller = recoveryController();
        addTearDown(controller.dispose);
        await showScreen(tester, controller);
        final banner = find.byType(BaterikuFeedbackBanner);
        final primary = recoveryAction(primaryLabel);
        final change = recoveryAction('Change phone number');
        expect(
          tester.getBottomLeft(find.text('Verify OTP')).dy,
          lessThan(tester.getTopLeft(find.text('Phone number')).dy),
        );
        expect(find.text('+60 1112345678'), findsOneWidget);
        final scrollable = find.byType(Scrollable).first;
        await tester.scrollUntilVisible(banner, 100, scrollable: scrollable);
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(banner).dy, greaterThanOrEqualTo(100));
        await tester.scrollUntilVisible(primary, 100, scrollable: scrollable);
        await tester.pumpAndSettle();
        expect(tester.getBottomLeft(primary).dy, lessThanOrEqualTo(361));
        await tester.scrollUntilVisible(change, 100, scrollable: scrollable);
        await tester.pumpAndSettle();
        expectFooterLayout(tester, primaryLabel);
        expect(tester.getBottomLeft(change).dy, lessThanOrEqualTo(361));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
