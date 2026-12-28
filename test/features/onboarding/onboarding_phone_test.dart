import 'dart:async';

import 'package:bateriku_ui/app/state/submission_state.dart';
import 'package:bateriku_ui/design_system/assets/bateriku_assets.dart';
import 'package:bateriku_ui/design_system/theme/bateriku_theme.dart';
import 'package:bateriku_ui/design_system/tokens/bateriku_tokens.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_app_header.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_button.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_control_action.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_option_row.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_text_link.dart';
import 'package:bateriku_ui/features/onboarding/screens/onboarding_country_sheet.dart';
import 'package:bateriku_ui/features/onboarding/screens/onboarding_phone_screen.dart';
import 'package:bateriku_ui/features/onboarding/state/onboarding_entry_controller.dart';
import 'package:bateriku_ui/features/onboarding/state/onboarding_phone_controller.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_phone_preview.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_preview_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  OnboardingPhoneController createController(
    PhoneCodeSender send, {
    OnboardingAuthIntent intent = OnboardingAuthIntent.createAccount,
  }) {
    final controller = OnboardingPhoneController(
      countries: const [OnboardingPhoneFixture.malaysia],
      initialCountry: OnboardingPhoneFixture.malaysia,
      intent: intent,
      validate: OnboardingPhoneFixture.validate,
      send: send,
    );
    addTearDown(controller.dispose);
    return controller;
  }

  test(
    'empty and invalid values cannot send, normalized fixture submits once',
    () async {
      final requests = <PhoneVerificationRequest>[];
      final response = Completer<SubmissionOutcome<PhoneVerificationRequest>>();
      final controller = createController((request) {
        requests.add(request);
        return response.future;
      });
      expect(controller.canSubmit, isFalse);
      expect(controller.error, isNull);
      expect(await controller.submit(), isNull);
      controller.changeNumber('11 123');
      expect(controller.error, 'Invalid phone number');
      expect(await controller.submit(), isNull);
      expect(requests, isEmpty);
      controller.changeNumber('11 12345678');
      expect(controller.error, isNull);
      expect(controller.canSubmit, isTrue);
      final first = controller.submit();
      expect(controller.phase, SubmissionPhase.submitting);
      expect(controller.canEdit, isFalse);
      controller.changeNumber('changed while pending');
      expect(controller.input, '11 12345678');
      expect(await controller.submit(), isNull);
      expect(requests, hasLength(1));
      final request = requests.single;
      expect(request.displayNumber, '+60 1112345678');
      expect(request.countryId, 'MY');
      expect(request.intent, OnboardingAuthIntent.createAccount);
      response.complete(SubmissionConfirmed(request));
      expect(await first, request);
      expect(controller.phase, SubmissionPhase.confirmed);
      expect(await controller.submit(), isNull);
      expect(requests, hasLength(1));
    },
  );

  test('changing an injected country re-evaluates the existing draft against its policy', () async {
    const other = OnboardingCountry(
      id: 'test-only',
      name: 'Test country',
      dialCode: '+000',
      flagAsset: '',
    );
    final seen = <String>[];
    final controller = OnboardingPhoneController(
      countries: const [OnboardingPhoneFixture.malaysia, other],
      initialCountry: OnboardingPhoneFixture.malaysia,
      intent: OnboardingAuthIntent.signIn,
      validate: (country, input) {
        seen.add(country.id);
        return input.isEmpty
            ? const PhoneValidation.empty()
            : PhoneValidation.valid(
                country.id == 'test-only' ? 'fixture-other' : 'fixture-my',
              );
      },
      send: (request) async => SubmissionConfirmed(request),
    );
    addTearDown(controller.dispose);
    controller.changeNumber('test input');
    controller.selectCountry('unknown');
    expect(controller.country.id, 'MY');
    controller.selectCountry(other.id);
    expect(controller.input, 'test input');
    expect(seen.last, 'test-only');
    final request = (await controller.submit())!;
    expect(request.countryId, other.id);
    expect(request.nationalNumber, 'fixture-other');
    expect(request.intent, OnboardingAuthIntent.signIn);
  });

  test(
    'an explicitly retryable fixture preserves the validated request',
    () async {
      final requests = <PhoneVerificationRequest>[];
      final controller = createController((request) async {
        requests.add(request);
        return requests.length == 1
            ? const SubmissionRetryAllowed()
            : SubmissionConfirmed(request);
      });
      controller.changeNumber(OnboardingPhoneFixture.sampleNumber);
      expect(await controller.submit(), isNull);
      expect(controller.phase, SubmissionPhase.retryAllowed);
      expect(controller.input, OnboardingPhoneFixture.sampleNumber);
      expect(controller.canSubmit, isTrue);
      final success = await controller.submit();
      expect(success, requests.first);
      expect(requests, [requests.first, requests.first]);
    },
  );

  test(
    'uncertain result or mismatched destination blocks repeated send',
    () async {
      var calls = 0;
      final controller = createController((request) async {
        calls++;
        return SubmissionConfirmed((
          countryId: request.countryId,
          dialCode: request.dialCode,
          nationalNumber: 'different',
          intent: request.intent,
        ));
      });
      controller.changeNumber(OnboardingPhoneFixture.sampleNumber);
      expect(await controller.submit(), isNull);
      expect(controller.phase, SubmissionPhase.uncertain);
      expect(controller.canSubmit, isFalse);
      expect(await controller.submit(), isNull);
      expect(calls, 1);
    },
  );

  test('a closed route discards its late send result', () async {
    final response = Completer<SubmissionOutcome<PhoneVerificationRequest>>();
    late PhoneVerificationRequest submitted;
    final controller = OnboardingPhoneController(
      countries: const [OnboardingPhoneFixture.malaysia],
      initialCountry: OnboardingPhoneFixture.malaysia,
      intent: OnboardingAuthIntent.signIn,
      validate: OnboardingPhoneFixture.validate,
      send: (request) {
        submitted = request;
        return response.future;
      },
    );
    controller.changeNumber(OnboardingPhoneFixture.sampleNumber);
    final pending = controller.submit();
    controller.dispose();
    response.complete(SubmissionConfirmed(submitted));
    expect(await pending, isNull);
  });

  Future<void> pumpPhone(
    WidgetTester tester,
    OnboardingPhoneController controller, {
    Future<void> Function(BuildContext, PhoneVerificationRequest)? onVerified,
    Future<void> Function(BuildContext, OnboardingPolicyLink)? onPolicy,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: BaterikuTheme.verifiedLight,
        home: OnboardingPhoneScreen(
          controller: controller,
          onClose: () {},
          openPolicy: onPolicy ?? (_, _) async {},
          openVerification: onVerified ?? (_, _) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  BaterikuButton continueButton(WidgetTester tester) => tester.widget(
    find.byWidgetPredicate(
      (widget) => widget is BaterikuButton && widget.label == 'Continue',
    ),
  );
  Finder field = find.byType(TextField);

  testWidgets(
    'invalid phone legal links keep compact left-aligned visuals and independent touch targets',
    (tester) async {
      // The widget-test font is monospace Ahem, so allow its wider text
      // to fit the two-line reference layout.
      tester.view.physicalSize = const Size(600, 874);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 62);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetViewInsets);
      final controller = createController(
        (request) async => SubmissionConfirmed(request),
      );
      final opened = <OnboardingPolicyLink>[];
      await pumpPhone(
        tester,
        controller,
        onPolicy: (_, link) async {
          opened.add(link);
        },
      );
      await tester.enterText(field, '11 123');
      await tester.pumpAndSettle();
      final caption = tester.getRect(
        find.text('Joining our app means you agree with our'),
      );
      final terms = tester.getRect(find.text('Terms of Use'));
      final privacy = tester.getRect(find.text('Privacy Policy'));
      final termsTarget = tester.getRect(
        find.widgetWithText(BaterikuTextLink, 'Terms of Use'),
      );
      final privacyTarget = tester.getRect(
        find.widgetWithText(BaterikuTextLink, 'Privacy Policy'),
      );
      final action = tester.getRect(
        find.widgetWithText(BaterikuButton, 'Continue'),
      );
      expect(caption.left, BaterikuSpace.space16);
      expect(terms.left, caption.left);
      expect(terms.top, closeTo(caption.bottom, 1));
      expect(privacy.bottom, closeTo(terms.bottom, 1));
      expect(action.top - terms.bottom, closeTo(BaterikuSpace.space6, 1));
      expect(termsTarget.height, greaterThanOrEqualTo(44));
      expect(privacyTarget.height, greaterThanOrEqualTo(44));
      expect(termsTarget.right, lessThanOrEqualTo(privacyTarget.left));
      expect(
        termsTarget.top,
        greaterThanOrEqualTo(
          tester.getRect(find.text('Invalid phone number')).bottom,
        ),
      );
      expect(termsTarget.bottom, lessThanOrEqualTo(action.top));
      expect(continueButton(tester).onPressed, isNull);
      await tester.tapAt(termsTarget.center);
      await tester.pumpAndSettle();
      await tester.tapAt(privacyTarget.center);
      await tester.pumpAndSettle();
      expect(opened, [
        OnboardingPolicyLink.terms,
        OnboardingPolicyLink.privacy,
      ]);
      expect(controller.input, '11 123');
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
    },
  );

  testWidgets(
    'country prefix renders verified flag and chevron instance frames',
    (tester) async {
      final controller = createController(
        (request) async => SubmissionConfirmed(request),
      );
      await pumpPhone(tester, controller);
      Finder asset(String path) => find.byWidgetPredicate(
        (widget) =>
            widget is SvgPicture &&
            widget.bytesLoader is SvgAssetLoader &&
            (widget.bytesLoader as SvgAssetLoader).assetName == path,
      );
      final flag = asset(BaterikuAssets.malaysiaFlag);
      final chevron = asset(BaterikuAssets.chevronDownIcon);
      expect(tester.getSize(flag), const Size(24, 24));
      expect(tester.widget<SvgPicture>(flag).fit, BoxFit.fill);
      expect(tester.getSize(chevron), const Size(24, 24));
      final slot = find.ancestor(
        of: chevron,
        matching: find.byType(OverflowBox),
      );
      expect(tester.getSize(slot), const Size(18, 18));
      expect(tester.getTopLeft(chevron), tester.getTopLeft(slot));
      expect(
        tester.getSize(find.byType(BaterikuControlAction)).height,
        greaterThanOrEqualTo(44),
      );
      await tester.tap(find.byType(BaterikuControlAction));
      await tester.pumpAndSettle();
      expect(find.byType(OnboardingCountrySheet), findsOneWidget);
    },
  );

  testWidgets(
    'phone field uses charcoal focus and red text error with disabled action',
    (tester) async {
      var calls = 0;
      final controller = createController((request) async {
        calls++;
        return SubmissionConfirmed(request);
      });
      await pumpPhone(tester, controller);
      final input = tester.widget<TextField>(field);
      expect(input.focusNode!.hasFocus, isTrue);
      expect(input.cursorColor, BaterikuSemanticColors.surfaceAssistance);
      expect(input.style!.color, BaterikuSemanticColors.surfaceAssistance);
      expect(
        (input.decoration!.focusedBorder! as OutlineInputBorder)
            .borderSide
            .color,
        BaterikuSemanticColors.surfaceAssistance,
      );
      expect(continueButton(tester).onPressed, isNull);
      await tester.enterText(field, '11 123');
      await tester.pumpAndSettle();
      expect(find.text('Invalid phone number'), findsOneWidget);
      expect(
        (tester.widget<TextField>(field).decoration!.focusedBorder!
                as OutlineInputBorder)
            .borderSide
            .color,
        BaterikuLightColors.statusErrorText,
      );
      expect(continueButton(tester).onPressed, isNull);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(calls, 0);
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
      await tester.enterText(field, OnboardingPhoneFixture.sampleNumber);
      await tester.pumpAndSettle();
      expect(find.text('Invalid phone number'), findsNothing);
      expect(continueButton(tester).onPressed, isNotNull);
    },
  );

  testWidgets(
    'country selector reuses option row and Done, Cancel and selected-row activation retain input',
    (tester) async {
      final controller = createController(
        (request) async => SubmissionConfirmed(request),
      );
      await pumpPhone(tester, controller);
      await tester.enterText(field, OnboardingPhoneFixture.sampleNumber);
      await tester.pumpAndSettle();
      for (final label in ['Done', 'Cancel', 'Malaysia']) {
        await tester.tap(find.byType(BaterikuControlAction));
        await tester.pumpAndSettle();
        expect(find.byType(OnboardingCountrySheet), findsOneWidget);
        expect(find.byType(BaterikuOptionRow<String>), findsOneWidget);
        if (label == 'Malaysia') {
          await tester.tap(find.text(label));
        } else {
          await tester.tap(find.widgetWithText(BaterikuButton, label));
        }
        await tester.pumpAndSettle();
        expect(find.byType(OnboardingCountrySheet), findsNothing);
        expect(
          tester.widget<TextField>(field).controller!.text,
          OnboardingPhoneFixture.sampleNumber,
        );
        expect(controller.country.id, 'MY');
      }
    },
  );

  testWidgets(
    'sign-up and sign-in each show exact normalized number at verification handoff',
    (tester) async {
      await tester.pumpWidget(const OnboardingPreviewApp());
      for (final label in ['Sign-up phone entry', 'Sign-in phone entry']) {
        await tester.tap(find.widgetWithText(BaterikuButton, label));
        await tester.pumpAndSettle();
        await tester.enterText(field, '11 12345678');
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(BaterikuButton, 'Continue'));
        await tester.pumpAndSettle();
        expect(find.text('Verify OTP'), findsOneWidget);
        expect(
          find.textContaining('+60 1112345678', findRichText: true),
          findsOneWidget,
        );
        await tester.tap(find.byType(BaterikuHeaderAction));
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(field).controller!.text, '11 12345678');
        expect(continueButton(tester).onPressed, isNotNull);
        await tester.tap(find.widgetWithText(BaterikuButton, 'Continue'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('+60 1112345678', findRichText: true),
          findsOneWidget,
        );
        await tester.tap(find.byType(BaterikuHeaderAction));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(BaterikuHeaderAction));
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets('legal-link recovery retains phone number and does not send', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: BaterikuTheme.verifiedLight,
        home: const OnboardingPhonePreview(
          intent: OnboardingAuthIntent.createAccount,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(field, OnboardingPhoneFixture.sampleNumber);
    await tester.pumpAndSettle();
    for (final label in ['Terms of Use', 'Privacy Policy']) {
      await tester.tap(find.widgetWithText(BaterikuTextLink, label));
      await tester.pumpAndSettle();
      expect(find.text(label), findsOneWidget);
      await tester.tap(
        find.widgetWithText(BaterikuButton, 'Back to phone number'),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(field).controller!.text,
        OnboardingPhoneFixture.sampleNumber,
      );
      expect(continueButton(tester).onPressed, isNotNull);
    }
  });

  testWidgets(
    'pending request is protected; retryable failure preserves input then hands off',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: BaterikuTheme.verifiedLight,
          home: const OnboardingPhonePreview(
            intent: OnboardingAuthIntent.signIn,
            scenario: PhonePreviewScenario.retry,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(BaterikuButton, 'Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Unable to request verification code'), findsOneWidget);
      expect(
        tester.widget<TextField>(field).controller!.text,
        OnboardingPhoneFixture.sampleNumber,
      );
      await tester.ensureVisible(
        find.widgetWithText(BaterikuButton, 'Continue'),
      );
      await tester.tap(find.widgetWithText(BaterikuButton, 'Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Verify OTP'), findsOneWidget);
    },
  );

  testWidgets('loading disables phone editing and repeat activation', (
    tester,
  ) async {
    final response = Completer<SubmissionOutcome<PhoneVerificationRequest>>();
    var calls = 0;
    final controller = createController((request) {
      calls++;
      return response.future;
    });
    await pumpPhone(tester, controller);
    await tester.enterText(field, OnboardingPhoneFixture.sampleNumber);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(BaterikuButton, 'Continue'));
    await tester.pumpAndSettle();
    expect(continueButton(tester).isLoading, isTrue);
    expect(tester.widget<TextField>(field).enabled, isFalse);
    expect(await controller.submit(), isNull);
    expect(calls, 1);
    response.complete(const SubmissionRetryAllowed());
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(field).controller!.text,
      OnboardingPhoneFixture.sampleNumber,
    );
    expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
  });

  testWidgets(
    'compact viewport with keyboard and 2x text keeps action above keyboard',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = createController(
        (request) async => SubmissionConfirmed(request),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: BaterikuTheme.verifiedLight,
          builder: (_, child) => MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 640),
              textScaler: TextScaler.linear(2),
              padding: EdgeInsets.only(top: 44),
              viewInsets: EdgeInsets.only(bottom: 279),
            ),
            child: child!,
          ),
          home: OnboardingPhoneScreen(
            controller: controller,
            onClose: () {},
            openPolicy: (_, _) async {},
            openVerification: (_, _) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(field, '11 123');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(find.widgetWithText(BaterikuButton, 'Continue')).bottom,
        lessThanOrEqualTo(361),
      );
      expect(continueButton(tester).onPressed, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'physical touch targets remain usable after keyboard dismissal and lifecycle interruption',
    (tester) async {
      tester.view.physicalSize = const Size(402, 874);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const OnboardingPreviewApp());

      Future<void> touch(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tapAt(tester.getCenter(finder));
        await tester.pumpAndSettle();
      }

      // Enter through the actual Welcome -> auth route as well as the direct
      // scenario launcher. Do not use semantics actions or enterText(widget),
      // which can programmatically focus the field and mask hit-test defects.
      final guest = find.widgetWithText(BaterikuButton, 'Returning guest');
      await tester.scrollUntilVisible(guest, 250);
      await tester.ensureVisible(guest);
      await tester.pumpAndSettle();
      await touch(guest);
      await touch(find.widgetWithText(BaterikuButton, 'Create an account'));
      expect(find.byType(OnboardingPhoneScreen), findsOneWidget);
      tester.testTextInput.hide();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      await touch(find.byType(BaterikuControlAction));
      expect(find.byType(OnboardingCountrySheet), findsOneWidget);
      await touch(find.widgetWithText(BaterikuButton, 'Cancel'));
      expect(find.byType(OnboardingCountrySheet), findsNothing);

      for (final link in ['Terms of Use', 'Privacy Policy']) {
        await touch(find.widgetWithText(BaterikuTextLink, link));
        expect(find.text(link), findsOneWidget);
        await touch(
          find.widgetWithText(BaterikuButton, 'Back to phone number'),
        );
        expect(find.byType(OnboardingPhoneScreen), findsOneWidget);
      }

      tester.testTextInput.hide();
      final fieldBounds = tester.getRect(field);
      await tester.tapAt(Offset(fieldBounds.right - 32, fieldBounds.center.dy));
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isTrue);
      tester.testTextInput.enterText('11 123');
      await tester.pumpAndSettle();
      expect(find.text('Invalid phone number'), findsOneWidget);
      expect(continueButton(tester).onPressed, isNull);
      tester.testTextInput.enterText(OnboardingPhoneFixture.sampleNumber);
      await tester.pumpAndSettle();
      expect(continueButton(tester).onPressed, isNotNull);
      await touch(find.widgetWithText(BaterikuButton, 'Continue'));
      expect(find.text('Verify OTP'), findsOneWidget);
      await touch(find.byType(BaterikuHeaderAction));
      expect(
        tester.widget<TextField>(field).controller!.text,
        OnboardingPhoneFixture.sampleNumber,
      );
      await touch(find.byType(BaterikuHeaderAction));
      expect(find.text('Welcome to Bateriku'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
