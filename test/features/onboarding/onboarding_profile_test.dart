import 'dart:async';

import 'package:bateriku_ui/app/navigation/app_route.dart';
import 'package:bateriku_ui/app/state/confirmed_session.dart';
import 'package:bateriku_ui/app/state/submission_state.dart';
import 'package:bateriku_ui/design_system/theme/bateriku_theme.dart';
import 'package:bateriku_ui/design_system/tokens/bateriku_tokens.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_button.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_feedback.dart';
import 'package:bateriku_ui/features/onboarding/screens/onboarding_profile_screen.dart';
import 'package:bateriku_ui/features/onboarding/state/onboarding_entry_controller.dart';
import 'package:bateriku_ui/features/onboarding/state/onboarding_otp_controller.dart';
import 'package:bateriku_ui/features/onboarding/state/onboarding_profile_controller.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_otp_preview.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_phone_preview.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_preview_app.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_profile_fixture.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const verifiedId = 'fixture-verified-challenge';
const validDraft = (
  name: OnboardingProfileFixture.sampleName,
  email: OnboardingProfileFixture.sampleEmail,
);
const created = ProfileCreated(
  verifiedChallengeId: verifiedId,
  accountId: OnboardingProfileFixture.accountId,
);
const phoneRequest = (
  countryId: 'MY',
  dialCode: '+60',
  nationalNumber: OnboardingPhoneFixture.sampleNumber,
  intent: OnboardingAuthIntent.createAccount,
);

void main() {
  final nameField = find.descendant(
    of: find.byKey(const ValueKey('profile-name')),
    matching: find.byType(TextField),
  );
  final emailField = find.descendant(
    of: find.byKey(const ValueKey('profile-email')),
    matching: find.byType(TextField),
  );
  final otp = find.byKey(const ValueKey('onboarding-otp-editor'));
  Finder button(String label) => find.byWidgetPredicate(
    (widget) => widget is BaterikuButton && widget.label == label,
  );

  ConfirmedSession guestSession() {
    final session = ConfirmedSession();
    addTearDown(session.dispose);
    return session;
  }

  OnboardingProfileController makeController(
    ConfirmedSession session, {
    required ProfileSaveAction save,
    ProfileSaveAction? reconcile,
    ProfileDraft initialDraft = validDraft,
  }) {
    final controller = OnboardingProfileController(
      verifiedChallengeId: verifiedId,
      session: session,
      validate: OnboardingProfileFixture.validate,
      save: save,
      reconcile: reconcile ?? (_) async => const SubmissionUncertain(),
      initialDraft: initialDraft,
    );
    addTearDown(controller.dispose);
    return controller;
  }

  Future<void> showProfile(
    WidgetTester tester,
    OnboardingProfileController controller, {
    Future<void> Function(ProfileCreated)? onCreated,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: BaterikuTheme.verifiedLight,
        home: OnboardingProfileScreen(
          controller: controller,
          onBack: () {},
          onCreated: onCreated ?? (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  test(
    'requires both fields and produces zero save calls for invalid input',
    () async {
      final session = guestSession();
      var calls = 0;
      final controller = makeController(
        session,
        initialDraft: (name: '', email: ''),
        save: (_) async {
          calls++;
          return const SubmissionConfirmed(created);
        },
      );
      expect(controller.canSubmit, isFalse);
      await controller.submit();
      controller.updateName(validDraft.name);
      controller.updateEmail('demo@');
      expect(controller.emailError, 'Enter a valid email address.');
      await controller.submit();
      expect(calls, 0);
      controller.updateEmail(validDraft.email);
      expect(controller.canSubmit, isTrue);
      expect(await controller.submit(), same(created));
      expect(calls, 1);
      expect(controller.phase, SubmissionPhase.confirmed);
      expect(controller.canSubmit, isFalse);
      expect(session.accountId, isNull);
    },
  );

  test('pending save blocks duplicate activation and draft mutation', () async {
    final session = guestSession();
    final pending = Completer<SubmissionOutcome<ProfileCreated>>();
    var calls = 0;
    final controller = makeController(
      session,
      save: (_) {
        calls++;
        return pending.future;
      },
    );
    final first = controller.submit();
    expect(controller.isBusy, isTrue);
    await controller.submit();
    controller.updateName('Changed');
    expect(controller.draft, validDraft);
    expect(calls, 1);
    expect(session.accountId, isNull);
    pending.complete(const SubmissionConfirmed(created));
    expect(await first, same(created));
    expect(session.accountId, isNull);
  });

  test(
    'explicit retry retains the same attempt; edited details start a new one',
    () async {
      final session = guestSession();
      final attempts = <ProfileSaveAttempt>[];
      final controller = makeController(
        session,
        save: (attempt) async {
          attempts.add(attempt);
          return const SubmissionRetryAllowed();
        },
      );
      await controller.submit();
      expect(controller.saveFailure, isTrue);
      expect(controller.draft, validDraft);
      await controller.submit();
      expect(attempts[1], same(attempts[0]));
      controller.editProfile();
      controller.updateEmail('updated@example.test');
      expect(controller.draft.name, validDraft.name);
      await controller.submit();
      expect(attempts[2], isNot(same(attempts[1])));
      expect(attempts[2].draft.email, 'updated@example.test');
    },
  );

  test('unknown write can only reconcile the same attempt', () async {
    final session = guestSession();
    ProfileSaveAttempt? attempted;
    final controller = makeController(
      session,
      save: (attempt) async {
        attempted = attempt;
        throw StateError('Fixture transport problem');
      },
      reconcile: (attempt) async {
        expect(attempt, same(attempted));
        return const SubmissionConfirmed(created);
      },
    );
    expect(await controller.submit(), isNull);
    expect(controller.uncertain, isTrue);
    expect(controller.canSubmit, isFalse);
    controller.updateEmail('changed@example.test');
    expect(controller.draft, validDraft);
    expect(await controller.submit(), isNull);
    expect(await controller.reconcile(), same(created));
    expect(session.accountId, isNull);
  });

  test(
    'mismatched acknowledgement is uncertain and denied data cleared',
    () async {
      final session = guestSession();
      final controller = makeController(
        session,
        save: (_) async => const SubmissionConfirmed(
          ProfileCreated(verifiedChallengeId: 'other', accountId: 'account'),
        ),
        reconcile: (_) async => const SubmissionDenied(),
      );
      expect(await controller.submit(), isNull);
      expect(controller.canSubmit, isFalse);
      expect(controller.canReconcile, isTrue);
      expect(await controller.reconcile(), isNull);
      expect(controller.unavailable, isTrue);
      expect(controller.draft, (name: '', email: ''));
      expect(session.accountId, isNull);
    },
  );

  for (final replaceSession in [false, true]) {
    test(
      'late success ignored after ${replaceSession ? 'session replacement' : 'abandon'}',
      () async {
        final session = guestSession();
        final pending = Completer<SubmissionOutcome<ProfileCreated>>();
        final controller = makeController(session, save: (_) => pending.future);
        final first = controller.submit();
        if (replaceSession) {
          session.replace('another-fixture-account');
        } else {
          controller.abandon();
        }
        pending.complete(const SubmissionConfirmed(created));
        expect(await first, isNull);
        expect(controller.draft, (name: '', email: ''));
        expect(controller.canSubmit, isFalse);
      },
    );
  }

  testWidgets(
    'default form dimensions, keyboard focus, inline error and valid submission',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 44, bottom: 34);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);
      final session = guestSession();
      final controller = makeController(
        session,
        initialDraft: (name: '', email: ''),
        save: (_) async => const SubmissionConfirmed(created),
      );
      ProfileCreated? acknowledged;
      await showProfile(
        tester,
        controller,
        onCreated: (value) async {
          acknowledged = value;
        },
      );
      expect(find.text('Let’s complete your profile'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Let’s complete your profile')).dy,
        100,
      );
      expect(tester.getSize(nameField).width, 328);
      expect(
        tester.getSize(nameField).height,
        closeTo(BaterikuComponentSizes.fieldBaselineHeight, 1),
      );
      expect(tester.getBottomLeft(button('Continue')).dy, 750);
      expect(
        tester.widget<BaterikuButton>(button('Continue')).onPressed,
        isNull,
      );
      await tester.tap(nameField);
      await tester.enterText(nameField, validDraft.name);
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(emailField).focusNode!.hasFocus, isTrue);
      final focusedEmail = tester.widget<TextField>(emailField);
      expect(focusedEmail.keyboardType, TextInputType.emailAddress);
      expect(
        focusedEmail.cursorColor,
        BaterikuSemanticColors.surfaceAssistance,
      );
      expect(
        (focusedEmail.decoration!.focusedBorder as OutlineInputBorder)
            .borderSide
            .color,
        BaterikuSemanticColors.surfaceAssistance,
      );
      await tester.enterText(emailField, 'demo@');
      await tester.pumpAndSettle();
      final error = find.text('Enter a valid email address.');
      expect(error, findsOneWidget);
      expect(
        tester.getTopLeft(error).dy,
        greaterThan(tester.getBottomLeft(emailField).dy),
      );
      expect(
        tester.widget<BaterikuButton>(button('Continue')).onPressed,
        isNull,
      );
      expect(session.accountId, isNull);
      await tester.enterText(emailField, validDraft.email);
      await tester.pumpAndSettle();
      expect(error, findsNothing);
      expect(tester.widget<TextField>(emailField).focusNode!.hasFocus, isTrue);
      await tester.tap(button('Continue'));
      await tester.pumpAndSettle();
      expect(acknowledged, same(created));
      expect(session.accountId, isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('invalid email recovery focuses editor and retains valid name', (
    tester,
  ) async {
    final session = guestSession();
    final controller = makeController(
      session,
      initialDraft: (name: validDraft.name, email: 'demo@'),
      save: (_) async => const SubmissionConfirmed(created),
    );
    final semantics = tester.ensureSemantics();
    await showProfile(tester, controller);
    expect(
      find.bySemanticsLabel(RegExp('Enter a valid email address')),
      findsOneWidget,
    );
    expect(find.byType(BaterikuFeedbackBanner), findsNothing);
    expect(button('Correct email'), findsOneWidget);
    expect(button('Back to profile'), findsOneWidget);
    await tester.tap(button('Correct email'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(emailField).focusNode!.hasFocus, isTrue);
    await tester.enterText(emailField, validDraft.email);
    await tester.pumpAndSettle();
    expect(controller.draft, validDraft);
    expect(button('Continue'), findsOneWidget);
    expect(
      tester.widget<BaterikuButton>(button('Continue')).onPressed,
      isNotNull,
    );
    await tester.pumpWidget(const SizedBox());
    semantics.dispose();
  });

  testWidgets(
    'failed save bottom action layout and duplicate pending retry protection',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 44, bottom: 34);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);
      final session = guestSession();
      final pending = Completer<SubmissionOutcome<ProfileCreated>>();
      var calls = 0;
      final controller = makeController(
        session,
        save: (_) {
          calls++;
          return calls == 1
              ? Future.value(const SubmissionRetryAllowed())
              : pending.future;
        },
      );
      ProfileCreated? acknowledged;
      await showProfile(
        tester,
        controller,
        onCreated: (value) async {
          acknowledged = value;
        },
      );
      await tester.tap(button('Continue'));
      await tester.pumpAndSettle();
      final banner = find.byType(BaterikuFeedbackBanner);
      expect(find.text('Couldn’t save your profile'), findsOneWidget);
      expect(controller.draft, validDraft);
      expect(
        tester.getBottomLeft(emailField).dy,
        lessThan(tester.getTopLeft(banner).dy),
      );
      expect(
        tester.getTopLeft(button('Try again')).dy -
            tester.getBottomLeft(banner).dy,
        16,
      );
      expect(
        tester.getTopLeft(button('Edit profile')).dy -
            tester.getBottomLeft(button('Try again')).dy,
        16,
      );
      expect(
        tester.getSize(banner).width,
        tester.getSize(button('Try again')).width,
      );
      expect(tester.getBottomLeft(button('Edit profile')).dy, 750);
      await tester.tap(button('Try again'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<BaterikuButton>(button('Try again')).isLoading,
        isTrue,
      );
      expect(
        tester.widget<BaterikuButton>(button('Edit profile')).onPressed,
        isNull,
      );
      expect(find.byType(BaterikuFeedbackBanner), findsOneWidget);
      await controller.submit();
      expect(calls, 2);
      expect(acknowledged, isNull);
      expect(session.accountId, isNull);
      pending.complete(const SubmissionConfirmed(created));
      await tester.pumpAndSettle();
      expect(acknowledged, same(created));
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Edit profile restores focus and retains values after failed save',
    (tester) async {
      final session = guestSession();
      final controller = makeController(
        session,
        save: (_) async => const SubmissionRetryAllowed(),
      );
      await showProfile(tester, controller);
      await tester.tap(emailField);
      await tester.pumpAndSettle();
      await tester.tap(button('Continue'));
      await tester.pumpAndSettle();
      await tester.tap(button('Edit profile'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(emailField).focusNode!.hasFocus, isTrue);
      expect(
        tester.widget<TextField>(nameField).controller!.text,
        validDraft.name,
      );
      expect(
        tester.widget<TextField>(emailField).controller!.text,
        validDraft.email,
      );
      expect(find.byType(BaterikuFeedbackBanner), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'compact 2x profile can scroll fields and recovery actions above keyboard',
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
      final session = guestSession();
      final controller = makeController(
        session,
        save: (_) async => const SubmissionRetryAllowed(),
      );
      await showProfile(tester, controller);
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(emailField, 100, scrollable: scrollable);
      await tester.pumpAndSettle();
      expect(tester.getBottomLeft(emailField).dy, lessThanOrEqualTo(361));
      await tester.scrollUntilVisible(
        button('Continue'),
        100,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      await tester.tap(button('Continue'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        button('Try again'),
        100,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      expect(
        tester.getBottomLeft(button('Try again')).dy,
        lessThanOrEqualTo(361),
      );
      await tester.scrollUntilVisible(
        button('Edit profile'),
        100,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      expect(
        tester.getBottomLeft(button('Edit profile')).dy,
        lessThanOrEqualTo(361),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final protected in [false, true]) {
    testWidgets(
      'confirmed new profile routes to ${protected ? 'exact pending booking' : 'Home'}',
      (tester) async {
        final fixture = OnboardingOtpFixture(
          request: phoneRequest,
          customer: const OtpNewCustomer(),
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: BaterikuTheme.verifiedLight,
            home: OnboardingOtpPreview(
              fixture: fixture,
              profileScenario: ProfilePreviewScenario.filled,
              protectedDestination: protected
                  ? const AppRoute.batteryPurchase((
                      draftId: 'fixture-profile-draft',
                      vehicleId: 'fixture-profile-vehicle',
                    ))
                  : null,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(OnboardingProfileScreen), findsNothing);
        await tester.enterText(otp, OnboardingOtpFixture.sampleCode);
        await tester.pumpAndSettle();
        expect(find.byType(OnboardingProfileScreen), findsOneWidget);
        expect(find.text('Signed-in Home handoff'), findsNothing);
        expect(find.text('Protected destination handoff'), findsNothing);
        await tester.tap(button('Continue'));
        await tester.pumpAndSettle();
        expect(
          find.text(
            protected
                ? 'Protected destination handoff'
                : 'Signed-in Home handoff',
          ),
          findsOneWidget,
        );
        if (protected) {
          expect(find.textContaining('fixture-profile-draft'), findsOneWidget);
        }
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'Welcome sign-up completes phone, OTP, profile and signed-in session',
    (tester) async {
      await tester.pumpWidget(const OnboardingPreviewApp());
      final guest = button('Returning guest');
      await tester.scrollUntilVisible(guest, 250);
      await tester.ensureVisible(guest);
      await tester.pumpAndSettle();
      await tester.tap(guest);
      await tester.pumpAndSettle();
      await tester.tap(button('Create an account'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField),
        phoneRequest.nationalNumber,
      );
      await tester.pumpAndSettle();
      await tester.tap(button('Continue'));
      await tester.pumpAndSettle();
      await tester.enterText(otp, OnboardingOtpFixture.sampleCode);
      await tester.pumpAndSettle();
      expect(find.text('Let’s complete your profile'), findsOneWidget);
      await tester.enterText(nameField, validDraft.name);
      await tester.enterText(emailField, validDraft.email);
      await tester.pumpAndSettle();
      await tester.tap(button('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Signed-in Home handoff'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('pending profile save stays on form and blocks repeated submit', (
    tester,
  ) async {
    final fixture = OnboardingOtpFixture(
      request: phoneRequest,
      customer: const OtpNewCustomer(),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: BaterikuTheme.verifiedLight,
        home: OnboardingOtpPreview(
          fixture: fixture,
          profileScenario: ProfilePreviewScenario.saveLoading,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(otp, OnboardingOtpFixture.sampleCode);
    await tester.pumpAndSettle();
    await tester.tap(button('Continue'));
    await tester.pumpAndSettle();
    final action = tester.widget<BaterikuButton>(button('Continue'));
    expect(action.isLoading, isTrue);
    expect(action.onPressed, isNull);
    expect(tester.widget<TextField>(nameField).enabled, isFalse);
    expect(tester.widget<TextField>(emailField).enabled, isFalse);
    expect(find.text('Signed-in Home handoff'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    // An abandoned uncertain write blocks reuse of the same fixture challenge.
    final reopened = fixture.createController();
    addTearDown(reopened.dispose);
    expect(reopened.phase, OnboardingOtpPhase.unavailable);
    expect(reopened.canEnter, isFalse);
    expect(reopened.canResend, isFalse);
  });

  testWidgets(
    'unknown save checks status, then routes only on acknowledgement',
    (tester) async {
      final fixture = OnboardingOtpFixture(
        request: phoneRequest,
        customer: const OtpNewCustomer(),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: BaterikuTheme.verifiedLight,
          home: OnboardingOtpPreview(
            fixture: fixture,
            profileScenario: ProfilePreviewScenario.uncertain,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(otp, OnboardingOtpFixture.sampleCode);
      await tester.pumpAndSettle();
      await tester.tap(button('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Profile save status unknown'), findsOneWidget);
      expect(tester.widget<TextField>(nameField).enabled, isFalse);
      expect(button('Continue'), findsNothing);
      expect(find.text('Signed-in Home handoff'), findsNothing);
      await tester.tap(button('Check status'));
      await tester.pumpAndSettle();
      expect(find.text('Signed-in Home handoff'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'denied profile outcome removes private input and does not sign in',
    (tester) async {
      final session = guestSession();
      final controller = makeController(
        session,
        save: (_) async => const SubmissionDenied(),
      );
      await showProfile(tester, controller);
      await tester.tap(button('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Unable to complete your profile'), findsOneWidget);
      expect(nameField, findsNothing);
      expect(emailField, findsNothing);
      expect(find.textContaining(validDraft.name), findsNothing);
      expect(session.accountId, isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
