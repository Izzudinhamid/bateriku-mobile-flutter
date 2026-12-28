import 'package:bateriku_ui/design_system/assets/bateriku_assets.dart';
import 'package:bateriku_ui/design_system/theme/bateriku_theme.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_app_header.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_button.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_stacked_footer.dart';
import 'package:bateriku_ui/features/onboarding/screens/onboarding_session_expired_screen.dart';
import 'package:bateriku_ui/features/onboarding/screens/onboarding_sign_in_gate.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_otp_preview.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_phone_preview.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_profile_fixture.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_protected_preview.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Finder button(String label) => find.widgetWithText(BaterikuButton, label);
  final bell = find.byWidgetPredicate(
    (w) =>
        w is BaterikuHeaderAction &&
        w.kind == BaterikuHeaderActionKind.notification,
  );
  final close = find.byWidgetPredicate(
    (w) =>
        w is BaterikuHeaderAction && w.kind == BaterikuHeaderActionKind.close,
  );
  final back = find.byWidgetPredicate(
    (w) => w is BaterikuHeaderAction && w.kind == BaterikuHeaderActionKind.back,
  );
  final otp = find.byKey(const ValueKey('onboarding-otp-editor'));

  Future<void> show(
    WidgetTester tester,
    ProtectedPreviewScenario scenario,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: BaterikuTheme.verifiedLight,
        home: OnboardingProtectedPreview(scenario: scenario),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> enterPhone(WidgetTester tester) async {
    await tester.enterText(
      find.byType(TextField),
      OnboardingPhoneFixture.sampleNumber,
    );
    await tester.pumpAndSettle();
    await tap(tester, button('Continue'));
    expect(otp, findsOneWidget);
  }

  Future<void> verify(WidgetTester tester) async {
    await tester.enterText(otp, OnboardingOtpFixture.sampleCode);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'notification gate uses exact artwork, content-aligned actions and shared typography',
    (tester) async {
      await show(tester, ProtectedPreviewScenario.returning);
      await tap(tester, bell);
      expect(find.text('Your notifications'), findsOneWidget);
      expect(find.text('Sign in to see your notifications'), findsOneWidget);
      expect(find.text('Access updates for your account.'), findsOneWidget);
      final artwork = find.byWidgetPredicate(
        (widget) =>
            widget is SvgPicture &&
            widget.bytesLoader is SvgAssetLoader &&
            (widget.bytesLoader as SvgAssetLoader).assetName ==
                BaterikuAssets.protectedIllustration,
      );
      expect(tester.getSize(artwork), const Size(120, 120));
      expect(tester.getTopLeft(artwork).dx, 16);
      final title = tester.widget<Text>(find.text('Your notifications'));
      expect(title.style!.fontSize, 20);
      expect(title.style!.height, 28 / 20);
      expect(
        tester.getTopLeft(button('Not now')).dy -
            tester.getBottomLeft(button('Sign in')).dy,
        16,
      );
      expect(tester.getTopLeft(button('Sign in')).dx, 16);
      expect(tester.getBottomLeft(button('Not now')).dy, lessThan(600));
      await tap(tester, button('Not now'));
      expect(find.text('Guest · public browsing'), findsOneWidget);
      expect(
        tester.widget<BaterikuHeaderAction>(bell).focusNode!.hasFocus,
        isTrue,
      );
    },
  );

  testWidgets(
    'returning customer resumes exact notifications then returns to selected category',
    (tester) async {
      await show(tester, ProtectedPreviewScenario.returning);
      await tap(tester, find.text('Essential'));
      await tap(tester, bell);
      await tap(tester, button('Sign in'));
      await enterPhone(tester);
      await verify(tester);
      expect(find.text('Notifications handoff'), findsOneWidget);
      expect(find.text('You’re signed in'), findsNothing);
      await tap(tester, button('Return to origin'));
      expect(find.text('Selected category: essential'), findsOneWidget);
      expect(
        tester.widget<BaterikuHeaderAction>(bell).focusNode!.hasFocus,
        isTrue,
      );
    },
  );

  testWidgets(
    'new customer must save actual profile before exact Add Vehicle resumption',
    (tester) async {
      await show(tester, ProtectedPreviewScenario.newCustomer);
      await tap(tester, button('Add your vehicle'));
      expect(find.text('Your vehicle'), findsOneWidget);
      expect(find.text('Sign in to save your vehicle'), findsOneWidget);
      expect(
        find.byType(SvgPicture),
        findsOneWidget,
      ); // Shared Back artwork only.
      await tap(tester, button('Sign in'));
      await enterPhone(tester);
      await verify(tester);
      expect(find.text('Let’s complete your profile'), findsOneWidget);
      expect(find.text('Add Vehicle handoff'), findsNothing);
      final name = find.descendant(
        of: find.byKey(const ValueKey('profile-name')),
        matching: find.byType(TextField),
      );
      final email = find.descendant(
        of: find.byKey(const ValueKey('profile-email')),
        matching: find.byType(TextField),
      );
      await tester.enterText(name, OnboardingProfileFixture.sampleName);
      await tester.enterText(email, OnboardingProfileFixture.sampleEmail);
      await tester.pumpAndSettle();
      await tap(tester, button('Continue'));
      expect(find.text('Add Vehicle handoff'), findsOneWidget);
      await tap(tester, button('Return to origin'));
      expect(find.text('Confirmed fixture session'), findsOneWidget);
    },
  );

  for (final step in ['phone', 'otp', 'profile']) {
    testWidgets('cancel from $step retains initiating category and focus', (
      tester,
    ) async {
      await show(tester, ProtectedPreviewScenario.newCustomer);
      await tap(tester, find.text('Car Services'));
      await tap(tester, button('Add your vehicle'));
      await tap(tester, button('Sign in'));
      if (step != 'phone') {
        await enterPhone(tester);
        if (step == 'profile') {
          await verify(tester);
          expect(find.text('Let’s complete your profile'), findsOneWidget);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
        } else {
          await tap(tester, back);
        }
      }
      await tap(tester, close);
      expect(find.text('Guest · public browsing'), findsOneWidget);
      expect(find.text('Selected category: carServices'), findsOneWidget);
      expect(
        tester
            .widget<BaterikuButton>(button('Add your vehicle'))
            .focusNode!
            .hasFocus,
        isTrue,
      );
    });
  }

  testWidgets(
    'booking cancellation preserves permitted draft and exact scroll offset',
    (tester) async {
      tester.view.physicalSize = const Size(360, 500);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await show(tester, ProtectedPreviewScenario.returning);
      final bookingButton = button('Resume protected booking');
      await tester.scrollUntilVisible(bookingButton, 150);
      await tester.pumpAndSettle();
      final scroll = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      final offset = scroll.pixels;
      expect(offset, greaterThan(0));
      await tap(tester, bookingButton);
      await tap(tester, close);
      expect(scroll.pixels, closeTo(offset, 1));
      expect(
        tester.widget<BaterikuButton>(bookingButton).focusNode!.hasFocus,
        isTrue,
      );
      await tap(tester, bookingButton);
      await enterPhone(tester);
      await verify(tester);
      expect(find.text('Booking handoff'), findsOneWidget);
      expect(
        find.text('Resumed draft: fixture-public-draft-06'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'expiry clears previous private data before continuing as guest',
    (tester) async {
      await show(tester, ProtectedPreviewScenario.expired);
      expect(find.text('fixture-private-vehicle'), findsOneWidget);
      expect(find.text('fixture-private-order'), findsOneWidget);
      await tap(tester, button('Expire session'));
      expect(find.byType(OnboardingSessionExpiredScreen), findsOneWidget);
      expect(find.text('Sign in again'), findsOneWidget);
      expect(find.text('fixture-private-order'), findsNothing);
      expect(find.byType(BaterikuStackedFooter), findsOneWidget);
      await tap(tester, button('Continue as guest'));
      expect(find.text('Guest · public browsing'), findsOneWidget);
      expect(find.text('Selected category: carServices'), findsOneWidget);
      expect(find.text('fixture-private-order'), findsNothing);
      expect(find.text('fixture-private-vehicle'), findsNothing);
    },
  );

  testWidgets(
    'expiry permits fresh authentication without restoring previous private data',
    (tester) async {
      await show(tester, ProtectedPreviewScenario.expired);
      await tap(tester, button('Expire session'));
      await tap(tester, button('Sign in'));
      await enterPhone(tester);
      await verify(tester);
      expect(find.text('Confirmed fixture session'), findsOneWidget);
      expect(find.text('fixture-private-order'), findsNothing);
      expect(find.text('fixture-private-vehicle'), findsNothing);
    },
  );

  testWidgets(
    'successful authentication with denied authorization shows safe recovery',
    (tester) async {
      await show(tester, ProtectedPreviewScenario.denied);
      await tap(tester, bell);
      await tap(tester, button('Sign in'));
      await enterPhone(tester);
      await verify(tester);
      expect(find.text('Destination unavailable'), findsOneWidget);
      expect(find.text('Notifications handoff'), findsNothing);
    },
  );

  testWidgets(
    'late and duplicate scenario exposes the real coordinator outcomes',
    (tester) async {
      await show(tester, ProtectedPreviewScenario.stale);
      await tap(tester, button('Run delayed and duplicate result check'));
      expect(find.textContaining('Cancelled result: ignored'), findsOneWidget);
      expect(find.textContaining('Duplicate result: ignored'), findsOneWidget);
      expect(
        find.textContaining('Exact Add Vehicle intent: preserved'),
        findsOneWidget,
      );
    },
  );

  for (final kind in OnboardingSignInGateKind.values) {
    testWidgets(
      '${kind.name} gate scrolls and supports enlarged text and keyboard activation',
      (tester) async {
        tester.view.physicalSize = const Size(360, 400);
        tester.view.devicePixelRatio = 1;
        tester.view.padding = const FakeViewPadding(top: 44, bottom: 20);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPadding);
        var cancelled = 0;
        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(
          MaterialApp(
            theme: BaterikuTheme.verifiedLight,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: OnboardingSignInGate(
              kind: kind,
              onSignIn: () {},
              onCancel: () => cancelled++,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.getTopLeft(find.byType(OnboardingProtectedHeader)).dy,
          44,
        );
        await tester.scrollUntilVisible(button('Not now'), 100);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final action = tester.widget<TextButton>(
          find.descendant(
            of: button('Not now'),
            matching: find.byType(TextButton),
          ),
        );
        expect(action.onPressed, isNotNull);
        // Traverse from the shared Back control to both actions.
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(cancelled, 1);
        expect(find.bySemanticsLabel('Not now'), findsOneWidget);
        semantics.dispose();
      },
    );
  }

  testWidgets(
    'session expiry remains reachable above safe area and IME at 2x',
    (tester) async {
      tester.view.physicalSize = const Size(360, 480);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 44, bottom: 24);
      tester.view.viewInsets = const FakeViewPadding(bottom: 180);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetViewInsets);
      var guest = false;
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          theme: BaterikuTheme.verifiedLight,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: OnboardingSessionExpiredScreen(
            onSignIn: () {},
            onContinueAsGuest: () => guest = true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(RegExp('Sign in again')), findsOneWidget);
      await tester.scrollUntilVisible(button('Continue as guest'), 100);
      await tester.pumpAndSettle();
      // Scroll the remaining inset spacer into view so the action is above the
      // simulated native keyboard.
      final scroll = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      scroll.jumpTo(scroll.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(
        tester.getBottomLeft(button('Continue as guest')).dy,
        lessThanOrEqualTo(300),
      );
      expect(
        tester.getTopLeft(button('Continue as guest')).dy -
            tester.getBottomLeft(button('Sign in')).dy,
        16,
      );
      await tester.tap(button('Continue as guest'));
      await tester.pumpAndSettle();
      expect(guest, isTrue);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    },
  );
}
