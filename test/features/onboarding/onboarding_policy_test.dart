import 'dart:async';

import 'package:bateriku_ui/app/state/submission_state.dart';
import 'package:bateriku_ui/design_system/assets/bateriku_assets.dart';
import 'package:bateriku_ui/design_system/theme/bateriku_theme.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_app_header.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_button.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_control_action.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_text_link.dart';
import 'package:bateriku_ui/features/onboarding/onboarding_policy_navigation.dart';
import 'package:bateriku_ui/features/onboarding/screens/onboarding_phone_screen.dart';
import 'package:bateriku_ui/features/onboarding/screens/onboarding_policy_review_screen.dart';
import 'package:bateriku_ui/features/onboarding/state/onboarding_entry_controller.dart';
import 'package:bateriku_ui/features/onboarding/state/onboarding_phone_controller.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_otp_preview.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_phone_preview.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_policy_fixture.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_preview_app.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const sample = OnboardingPhoneFixture.sampleNumber;
  final field = find.byType(TextField);
  final review = find.byType(OnboardingPolicyReviewScreen);
  final back = find.byWidgetPredicate(
    (w) => w is BaterikuHeaderAction && w.kind == BaterikuHeaderActionKind.back,
  );
  Finder link(String label) => find.widgetWithText(BaterikuTextLink, label);
  Finder action(String label) => find.widgetWithText(BaterikuButton, label);

  // A second injected country exists only in this test to distinguish
  // retained country identity and dial code from the approved Malaysia fixture.
  const other = OnboardingCountry(
    id: 'test-only',
    name: 'Test country',
    dialCode: '+000',
    flagAsset: BaterikuAssets.malaysiaFlag,
  );

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<OnboardingPhoneController> showPhone(
    WidgetTester tester,
    List<PhoneVerificationRequest> requests, {
    OnboardingPolicyNavigation? policy,
    OnboardingAuthIntent intent = OnboardingAuthIntent.createAccount,
    String input = sample,
    List<OnboardingCountry> countries = const [OnboardingPhoneFixture.malaysia],
    Future<void> Function(BuildContext, PhoneVerificationRequest)? verify,
  }) async {
    final controller = OnboardingPhoneController(
      countries: countries,
      initialCountry: OnboardingPhoneFixture.malaysia,
      intent: intent,
      initialInput: input,
      validate: (country, value) => OnboardingPhoneFixture.validate(
        OnboardingPhoneFixture.malaysia,
        value,
      ),
      send: (request) async {
        requests.add(request);
        return SubmissionConfirmed(request);
      },
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: BaterikuTheme.verifiedLight,
        home: OnboardingPhoneScreen(
          controller: controller,
          onClose: () {},
          openPolicy: (policy ?? onboardingPolicyFixture()).open,
          openVerification: verify ?? (_, _) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    return controller;
  }

  testWidgets('Terms matches the approved heading, inset, gap and footer', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 44, bottom: 34);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    final semantics = tester.ensureSemantics();
    final requests = <PhoneVerificationRequest>[];
    final controller = await showPhone(tester, requests);

    final policySemantics = tester.getSemantics(link('Terms of Use'));
    expect(policySemantics.getSemanticsData().label, 'Terms of Use');
    expect(policySemantics.getSemanticsData().flagsCollection.isLink, isTrue);
    expect(
      policySemantics.getSemanticsData().hasAction(SemanticsAction.tap),
      isTrue,
    );
    await tap(tester, link('Terms of Use'));
    expect(review, findsOneWidget);
    final title = find.text('Terms of Use');
    final content = find.text(
      'The approved app Terms of Use will appear here.',
    );
    final button = action('Back to phone number');
    expect(tester.getTopLeft(title), const Offset(16, 104));
    expect(tester.widget<Text>(title).style!.fontSize, 24);
    expect(tester.widget<Text>(title).style!.fontWeight, FontWeight.w600);
    expect(tester.getTopLeft(content).dy - tester.getBottomLeft(title).dy, 14);
    expect(tester.widget<Text>(content).style!.fontSize, 16);
    final bounds = tester.getRect(button);
    expect(bounds.left, 16);
    expect(bounds.width, 328);
    expect(bounds.bottom, 750);
    // The test font can wrap the long label; the shared button must grow.
    expect(bounds.height, greaterThanOrEqualTo(52));
    final buttonStyle = DefaultTextStyle.of(
      tester.element(find.text('Back to phone number')),
    ).style;
    expect(buttonStyle.fontSize, 16);
    expect(buttonStyle.height, 20 / 16);
    expect(buttonStyle.fontWeight, FontWeight.w600);
    expect(
      tester.getSemantics(title).getSemanticsData().flagsCollection.isHeader,
      isTrue,
    );
    semantics.dispose();
    expect(tester.getSize(back), const Size(48, 48));
    await tap(tester, back);
    expect(controller.input, sample);
    expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
    expect(requests, isEmpty);

    await tap(tester, link('Terms of Use'));
    await tap(tester, button);
    expect(controller.input, sample);
    expect(controller.error, isNull);
    expect(requests, isEmpty);
  });

  for (final intent in OnboardingAuthIntent.values) {
    testWidgets(
      '${intent.name} retains valid, invalid and empty input through both links',
      (tester) async {
        final requests = <PhoneVerificationRequest>[];
        final controller = await showPhone(tester, requests, intent: intent);
        for (final value in [sample, '11 123', '']) {
          await tester.enterText(field, value);
          await tester.pumpAndSettle();
          final error = controller.error;
          final canContinue = controller.canContinue;
          for (final label in ['Terms of Use', 'Privacy Policy']) {
            await tap(tester, link(label));
            if (label == 'Privacy Policy') {
              expect(
                find.textContaining('simulated external browser'),
                findsOneWidget,
              );
              expect(
                find.textContaining('https://example.test/privacy'),
                findsOneWidget,
              );
            }
            await tester.binding.handlePopRoute();
            await tester.pumpAndSettle();
            expect(controller.input, value);
            expect(tester.widget<TextField>(field).controller!.text, value);
            expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
            expect(controller.error, error);
            expect(controller.canContinue, canContinue);
            expect(controller.intent, intent);
            expect(requests, isEmpty);
          }
        }
      },
    );
  }

  testWidgets(
    'selected country and dial code survive legal navigation and send once',
    (tester) async {
      final requests = <PhoneVerificationRequest>[];
      final opened = <PhoneVerificationRequest>[];
      final controller = await showPhone(
        tester,
        requests,
        countries: const [OnboardingPhoneFixture.malaysia, other],
        verify: (_, request) async => opened.add(request),
      );
      await tap(tester, find.byType(BaterikuControlAction));
      await tap(tester, find.text(other.name));
      expect(controller.country, other);
      for (final label in ['Terms of Use', 'Privacy Policy']) {
        await tap(tester, link(label));
        await tap(tester, action('Back to phone number'));
        expect(controller.country, other);
        expect(controller.input, sample);
        expect(find.text('+000 '), findsOneWidget);
        expect(requests, isEmpty);
      }

      await tap(tester, action('Continue'));
      expect(requests, hasLength(1));
      expect(requests.single.countryId, other.id);
      expect(requests.single.dialCode, other.dialCode);
      expect(requests.single.nationalNumber, sample);

      // The acknowledged phone challenge is retained after legal review.
      await tap(tester, link('Terms of Use'));
      await tap(tester, action('Back to phone number'));
      expect(controller.confirmedRequest, requests.single);
      await tap(tester, action('Continue'));
      expect(requests, hasLength(1));
      expect(opened, [requests.single, requests.single]);
    },
  );

  testWidgets(
    'unavailable Terms and failed browser recover without changing draft',
    (tester) async {
      final requests = <PhoneVerificationRequest>[];
      final destinations = <Uri>[];
      final url = Uri.https('example.test', '/privacy');
      final policy = OnboardingPolicyNavigation(
        termsContent: null,
        privacyDestination: url,
        openBrowser: (_, destination) async {
          destinations.add(destination);
          throw const FormatException('fixture browser unavailable');
        },
      );
      final controller = await showPhone(
        tester,
        requests,
        policy: policy,
        input: '11 123',
      );
      for (final label in ['Terms of Use', 'Privacy Policy']) {
        await tap(tester, link(label));
        expect(
          tester.widget<OnboardingPolicyReviewScreen>(review).unavailable,
          isTrue,
        );
        final message = find.textContaining(
          'This policy is currently unavailable',
        );
        expect(message, findsOneWidget);
        final semantics = tester.ensureSemantics();
        await tester.pump();
        expect(
          tester
              .getSemantics(message)
              .getSemanticsData()
              .flagsCollection
              .isLiveRegion,
          isTrue,
        );
        semantics.dispose();
        await tap(tester, action('Back to phone number'));
        expect(controller.input, '11 123');
        expect(controller.error, 'Invalid phone number');
        expect(controller.canContinue, isFalse);
        expect(requests, isEmpty);
      }
      expect(destinations, [url]);
    },
  );

  testWidgets('missing or unsafe browser destination is never opened', (
    tester,
  ) async {
    final requests = <PhoneVerificationRequest>[];
    var calls = 0;
    for (final destination in [
      null,
      Uri.parse('file:///policy'),
      Uri.parse('https://user@example.test/privacy'),
    ]) {
      await showPhone(
        tester,
        requests,
        policy: OnboardingPolicyNavigation(
          termsContent: null,
          privacyDestination: destination,
          openBrowser: (_, _) async {
            calls++;
            return OnboardingPolicyBrowserResult.returned;
          },
        ),
      );
      await tap(tester, link('Privacy Policy'));
      expect(
        tester.widget<OnboardingPolicyReviewScreen>(review).unavailable,
        isTrue,
      );
      await tap(tester, back);
      await tester.pumpWidget(const SizedBox.shrink());
    }
    expect(calls, 0);
    expect(requests, isEmpty);
  });

  testWidgets(
    'pending browser handoff blocks duplicate links and OTP activation',
    (tester) async {
      final requests = <PhoneVerificationRequest>[];
      final browser = Completer<OnboardingPolicyBrowserResult>();
      final url = Uri.https('example.test', '/privacy');
      final destinations = <Uri>[];
      final controller = await showPhone(
        tester,
        requests,
        policy: OnboardingPolicyNavigation(
          termsContent: 'Development fixture',
          privacyDestination: url,
          openBrowser: (_, destination) {
            destinations.add(destination);
            return browser.future;
          },
        ),
      );
      await tap(tester, link('Privacy Policy'));
      await tap(tester, link('Privacy Policy'));
      await tap(tester, link('Terms of Use'));
      await tap(tester, action('Continue'));
      expect(destinations, [url]);
      expect(requests, isEmpty);
      expect(review, findsNothing);
      browser.complete(OnboardingPolicyBrowserResult.returned);
      await tester.pumpAndSettle();
      expect(controller.input, sample);
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
      await tap(tester, action('Continue'));
      expect(requests, hasLength(1));
      expect(requests.single.nationalNumber, sample);
    },
  );

  testWidgets(
    'keyboard activation of a policy link restores link focus on return',
    (tester) async {
      final requests = <PhoneVerificationRequest>[];
      await showPhone(tester, requests);
      bool termsFocused() =>
          Focus.of(tester.element(find.text('Terms of Use'))).hasFocus;
      for (var i = 0; i < 8 && !termsFocused(); i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
      }
      expect(termsFocused(), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(review, findsOneWidget);
      await tap(tester, back);
      expect(termsFocused(), isTrue);
      expect(requests, isEmpty);
      expect(tester.widget<TextField>(field).controller!.text, sample);
    },
  );

  testWidgets('disposed phone ignores late unavailable browser reply', (
    tester,
  ) async {
    final browser = Completer<OnboardingPolicyBrowserResult>();
    final requests = <PhoneVerificationRequest>[];
    await showPhone(
      tester,
      requests,
      policy: OnboardingPolicyNavigation(
        termsContent: null,
        privacyDestination: Uri.https('example.test', '/privacy'),
        openBrowser: (_, _) => browser.future,
      ),
    );
    await tap(tester, link('Privacy Policy'));
    await tester.pumpWidget(const SizedBox.shrink());
    browser.complete(OnboardingPolicyBrowserResult.unavailable);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(review, findsNothing);
    expect(requests, isEmpty);
  });

  testWidgets(
    'compact enlarged legal content scrolls and keeps return reachable',
    (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 44, bottom: 34);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final requests = <PhoneVerificationRequest>[];
      final controller = await showPhone(
        tester,
        requests,
        policy: OnboardingPolicyNavigation(
          termsContent: List.filled(
            15,
            'Development fixture content for scroll testing.',
          ).join('\n\n'),
          privacyDestination: null,
          openBrowser: (_, _) async =>
              OnboardingPolicyBrowserResult.unavailable,
        ),
      );
      await tap(tester, link('Terms of Use'));
      expect(review, findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        action('Back to phone number'),
        250,
        scrollable: find.byType(Scrollable).last,
      );
      await tap(tester, action('Back to phone number'));
      expect(controller.input, sample);
      expect(requests, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ONB-07 protected scenario keeps pending exact intent through policy links',
    (tester) async {
      await tester.pumpWidget(const OnboardingPreviewApp(startPolicies: true));
      await tester.pumpAndSettle();
      for (final label in [
        'Terms of Use · sign-up',
        'Privacy Policy · login',
        'Policy destination unavailable',
        'Partial or invalid phone number',
        'Policy return · protected action',
      ]) {
        expect(action(label), findsOneWidget);
      }
      await tap(tester, action('Policy return · protected action'));
      await tap(tester, find.text('Essential'));
      await tap(tester, action('Add your vehicle'));
      await tap(tester, action('Sign in'));
      await tester.enterText(field, sample);
      await tester.pumpAndSettle();
      for (final label in ['Terms of Use', 'Privacy Policy']) {
        await tap(tester, link(label));
        await tap(tester, action('Back to phone number'));
        expect(tester.widget<TextField>(field).controller!.text, sample);
        expect(find.text('Verify OTP'), findsNothing);
      }
      await tap(tester, action('Continue'));
      await tester.enterText(
        find.byKey(const ValueKey('onboarding-otp-editor')),
        OnboardingOtpFixture.sampleCode,
      );
      await tester.pumpAndSettle();
      expect(find.text('Add Vehicle handoff'), findsOneWidget);
      await tap(tester, action('Return to origin'));
      expect(find.text('Selected category: essential'), findsOneWidget);
    },
  );
}
