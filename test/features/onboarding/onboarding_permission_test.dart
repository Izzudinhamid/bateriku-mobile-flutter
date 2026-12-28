import 'dart:async';

import 'package:bateriku_ui/app/state/confirmed_session.dart';
import 'package:bateriku_ui/design_system/theme/bateriku_theme.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_app_header.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_button.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_option_row.dart';
import 'package:bateriku_ui/features/onboarding/onboarding_location_flow.dart';
import 'package:bateriku_ui/features/onboarding/screens/onboarding_location_screens.dart';
import 'package:bateriku_ui/features/onboarding/state/onboarding_permission_controller.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_otp_preview.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_permission_fixture.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_permission_preview.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_phone_preview.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_preview_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const granted = OnboardingPermissionFixture.granted;
  const denied = OnboardingPermissionFixture.denied;
  const undetermined = OnboardingPermissionFixture.undetermined;
  const restricted = OnboardingPermissionFixture.restricted;
  const unavailable = OnboardingPermissionController.unavailable;
  const location = OnboardingPermissionKind.location;
  const notifications = OnboardingPermissionKind.notifications;

  OnboardingPermissionController controller({
    required OnboardingPermissionReader read,
    required OnboardingPermissionReader request,
    ConfirmedSession? session,
    Future<OnboardingLocationAvailability> Function()? lookup,
  }) {
    final owner = session ?? ConfirmedSession();
    if (session == null) addTearDown(owner.dispose);
    final value = OnboardingPermissionController(
      session: owner,
      read: read,
      request: request,
      lookup: lookup ?? () async => OnboardingLocationAvailability.available,
    );
    addTearDown(value.dispose);
    return value;
  }

  test('a granted location is acknowledged without requesting again', () async {
    var requests = 0;
    final value = controller(
      read: (_) async => granted,
      request: (_) async {
        requests++;
        return granted;
      },
    );
    expect(await value.resolve(location), isTrue);
    expect(value.locationAvailable, isTrue);
    expect(value.location!.access, granted);
    expect(requests, 0);
  });

  test(
    'restricted, unavailable and fixed denial never request access',
    () async {
      var requests = 0;
      for (final status in [restricted, unavailable, denied]) {
        final value = controller(
          read: (_) async => status,
          request: (_) async {
            requests++;
            return granted;
          },
        );
        expect(await value.resolve(location), isTrue);
        expect(value.location!.access, status);
        expect(value.locationAvailable, isFalse);
        if (!status.canOpenSettings) {
          expect(
            await value.recoverLocation(
              () async => throw StateError('not allowed'),
            ),
            isNull,
          );
        }
      }
      expect(requests, 0);
    },
  );

  test(
    'one pending permission request blocks duplicate and cross-kind requests',
    () async {
      var requests = 0;
      final pending = Completer<OnboardingPermissionAccess>();
      final value = controller(
        read: (_) async => undetermined,
        request: (_) {
          requests++;
          return pending.future;
        },
      );
      final first = value.resolve(location);
      await Future<void>.delayed(Duration.zero);
      expect(value.isBusy, isTrue);
      expect(await value.resolve(location), isFalse);
      expect(await value.resolve(notifications), isFalse);
      pending.complete(denied);
      expect(await first, isTrue);
      expect(value.location!.access, denied);
      expect(value.isBusy, isFalse);
      expect(requests, 1);
    },
  );

  test(
    'Settings returns re-read status and never treat navigation as grant',
    () async {
      var status = denied;
      var reads = 0;
      var requests = 0;
      final value = controller(
        read: (_) async {
          reads++;
          return status;
        },
        request: (_) async {
          requests++;
          return granted;
        },
      );
      await value.resolve(location);
      expect(reads, 1);
      final pending = Completer<OnboardingSettingsExit>();
      final first = value.recoverLocation(() => pending.future);
      expect(
        await value.recoverLocation(
          () async => OnboardingSettingsExit.returned,
        ),
        isNull,
      );
      expect(await value.resolve(location), isFalse);
      pending.complete(OnboardingSettingsExit.returned);
      expect(await first, OnboardingSettingsExit.returned);
      expect(value.location!.access, denied);
      expect(reads, 2);
      expect(
        await value.recoverLocation(() async {
          status = granted;
          return OnboardingSettingsExit.returned;
        }),
        OnboardingSettingsExit.returned,
      );
      expect(value.locationAvailable, isTrue);
      expect(reads, 3);
      expect(requests, 0);
    },
  );

  test(
    'Settings failure preserves denied access and manual recovery',
    () async {
      var reads = 0;
      final value = controller(
        read: (_) async {
          reads++;
          return denied;
        },
        request: (_) async => granted,
      );
      await value.resolve(location);
      expect(
        await value.recoverLocation(
          () async => throw const FormatException('fixture'),
        ),
        OnboardingSettingsExit.unavailable,
      );
      expect(value.location!.access, denied);
      expect(reads, 1);
      expect(value.isBusy, isFalse);
    },
  );

  test('lookup failure is distinct from permission denial', () async {
    final value = controller(
      read: (_) async => granted,
      request: (_) async => granted,
      lookup: () async => OnboardingLocationAvailability.unavailable,
    );
    await value.resolve(location);
    expect(value.location!.access, granted);
    expect(
      value.location!.availability,
      OnboardingLocationAvailability.unavailable,
    );
    expect(value.locationAvailable, isFalse);
  });

  test(
    'cancelled request and stale lookup cannot overwrite newer state',
    () async {
      final old = Completer<OnboardingPermissionAccess>();
      var calls = 0;
      final value = controller(
        read: (_) async => undetermined,
        request: (_) => ++calls == 1 ? old.future : Future.value(denied),
      );
      final first = value.resolve(location);
      await Future<void>.delayed(Duration.zero);
      value.cancel();
      expect(await value.resolve(location), isTrue);
      old.complete(granted);
      expect(await first, isFalse);
      expect(value.location!.access, denied);
    },
  );

  test(
    'session replacement clears private results and rejects late Settings read',
    () async {
      final owner = ConfirmedSession(accountId: 'fixture-account');
      addTearDown(owner.dispose);
      final lateRead = Completer<OnboardingPermissionAccess>();
      var reads = 0;
      final value = controller(
        session: owner,
        read: (_) => ++reads == 1 ? Future.value(denied) : lateRead.future,
        request: (_) async => granted,
      );
      await value.resolve(location);
      final settings = value.recoverLocation(
        () async => OnboardingSettingsExit.returned,
      );
      await Future<void>.delayed(Duration.zero);
      owner.replace('next-fixture');
      lateRead.complete(granted);
      expect(await settings, isNull);
      expect(value.location, isNull);
      expect(value.notifications, isNull);
      expect(value.isBusy, isFalse);
    },
  );

  test('notification denial/unavailable leaves push disabled; grant is acknowledged', () async {
    for (final result in [denied, unavailable, granted]) {
      final value = controller(
        read: (_) async => undetermined,
        request: (_) async => result,
      );
      expect(await value.resolve(notifications), isTrue);
      expect(value.notifications, result);
      expect(value.notificationAuthorized, result == granted);
      expect(value.location, isNull);
    }
  });

  Finder button(String label) => find.widgetWithText(BaterikuButton, label);
  final back = find.byWidgetPredicate(
    (w) => w is BaterikuHeaderAction && w.kind == BaterikuHeaderActionKind.back,
  );
  Future<void> tap(WidgetTester tester, Finder target) async {
    if (target.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        target,
        120,
        scrollable: find.byType(Scrollable).last,
      );
    }
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> show(
    WidgetTester tester,
    PermissionPreviewScenario scenario,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: BaterikuTheme.verifiedLight,
        home: OnboardingPermissionPreview(scenario: scenario),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'denial recovery matches Figma with approved spacing and manual selection',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 44, bottom: 34);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);
      await show(tester, PermissionPreviewScenario.locationDenied);
      await tap(tester, button('Check location permission'));
      final title = find.text('Location access is off');
      final manual = button('Choose location manually');
      final settings = button('Settings');
      expect(tester.getTopLeft(title), const Offset(16, 104));
      expect(tester.widget<Text>(title).style!.fontSize, 24);
      expect(tester.getTopLeft(manual).dx, 16);
      expect(
        tester.getTopLeft(settings).dy - tester.getBottomLeft(manual).dy,
        16,
      );
      expect(tester.getBottomLeft(settings).dy, 750);
      expect(
        tester.getTopLeft(manual).dy -
            tester
                .getBottomLeft(
                  find.text(
                    'Choose a service location manually or change your location access in Settings.',
                  ),
                )
                .dy,
        16,
      );
      await tap(tester, manual);
      expect(find.byType(OnboardingManualLocationScreen), findsOneWidget);
      expect(find.byType(BaterikuOptionRow<String>), findsOneWidget);
      expect(find.text('Selected'), findsOneWidget);
      await tap(tester, button('Cancel'));
      expect(title, findsOneWidget);
      await tap(tester, manual);
      await tap(tester, button('Use this location'));
      expect(
        find.text('New-service location: Shah Alam, Selangor'),
        findsOneWidget,
      );
      expect(find.text('Location permission: denied'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final scenario in [
    PermissionPreviewScenario.settingsUnchanged,
    PermissionPreviewScenario.settingsGranted,
  ]) {
    testWidgets(
      '${scenario.name} uses verified Settings screen and rereads injected status',
      (tester) async {
        await show(tester, scenario);
        await tap(tester, button('Check location permission'));
        await tap(tester, button('Settings'));
        expect(find.byType(OnboardingLocationSettingsScreen), findsOneWidget);
        expect(find.text('Location access'), findsOneWidget);
        expect(
          tester.getTopLeft(button('Choose location manually')).dy -
              tester.getBottomLeft(button('Allow location')).dy,
          16,
        );
        await tap(tester, button('Allow location'));
        if (scenario == PermissionPreviewScenario.settingsUnchanged) {
          expect(find.text('Location access is off'), findsOneWidget);
          await tap(tester, back);
          expect(find.text('Location permission: denied'), findsOneWidget);
        } else {
          expect(find.text('Location permission: granted'), findsOneWidget);
          expect(find.text('Location permission acknowledged'), findsOneWidget);
        }
        expect(find.text('Location status reads: 2'), findsOneWidget);
        expect(find.text('Location permission requests: 0'), findsOneWidget);
        expect(find.text('Settings visits: 1'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'restricted and unavailable states keep manual path without impossible Settings',
    (tester) async {
      for (final scenario in [
        PermissionPreviewScenario.locationRestricted,
        PermissionPreviewScenario.locationUnavailable,
      ]) {
        await show(tester, scenario);
        await tap(tester, button('Check location permission'));
        expect(button('Choose location manually'), findsOneWidget);
        expect(button('Settings'), findsNothing);
        await tap(tester, button('Choose location manually'));
        await tap(tester, back);
        expect(button('Choose location manually'), findsOneWidget);
        await tap(tester, back);
        if (scenario == PermissionPreviewScenario.locationUnavailable) {
          await tap(tester, button('Simulate location lookup failure'));
          expect(find.text('Location unavailable'), findsOneWidget);
          await tap(tester, back);
          expect(find.text('Location permission: granted'), findsOneWidget);
          expect(find.text('Fixture lookup: unavailable'), findsOneWidget);
        }
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets(
    'notification denial continues to account confirmation with push disabled',
    (tester) async {
      await show(tester, PermissionPreviewScenario.notificationDenied);
      await tap(tester, button('Check notification permission'));
      expect(find.text('Push disabled'), findsOneWidget);
      expect(find.text('Notification requests: 1'), findsOneWidget);
      await tap(tester, button('Continue'));
      expect(find.text('You’re signed in'), findsOneWidget);
      await tap(tester, button('Continue to Home'));
      expect(find.text('Continued to account confirmation'), findsOneWidget);
      expect(find.text('Push disabled'), findsOneWidget);
    },
  );

  testWidgets(
    'compact enlarged chooser and recovery actions remain reachable',
    (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 44, bottom: 34);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final semantics = tester.ensureSemantics();
      await show(tester, PermissionPreviewScenario.locationDenied);
      await tap(tester, button('Check location permission'));
      await tap(tester, button('Choose location manually'));
      expect(find.byType(OnboardingManualLocationScreen), findsOneWidget);
      await tester.scrollUntilVisible(
        button('Use this location'),
        100,
        scrollable: find.byType(Scrollable).last,
      );
      await tap(tester, button('Use this location'));
      expect(tester.takeException(), isNull);
      semantics.dispose();
    },
  );

  testWidgets(
    'system Back invalidates a pending lookup before reverse animation completes',
    (tester) async {
      final pending = Completer<OnboardingLocationAvailability>();
      final value = controller(
        read: (_) async => granted,
        request: (_) async => granted,
        lookup: () => pending.future,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: BaterikuTheme.verifiedLight,
          home: Builder(
            builder: (context) => Scaffold(
              body: BaterikuButton(
                label: 'Open location',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<OnboardingLocationOutcome>(
                    builder: (_) => OnboardingLocationFlow(
                      controller: value,
                      locations: const [
                        OnboardingPermissionFixture.sampleLocation,
                      ],
                      recoveryCopy: (_) => (
                        title: 'Location unavailable',
                        message: 'Choose manually',
                      ),
                      openSettings: (_) async =>
                          OnboardingSettingsExit.unavailable,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tap(tester, button('Open location'));
      expect(value.isBusy, isTrue);
      await tester.binding.handlePopRoute();
      pending.complete(OnboardingLocationAvailability.available);
      await tester.pumpAndSettle();
      expect(value.location, isNull);
      expect(value.isBusy, isFalse);
      expect(button('Open location'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ten scenarios and cancelled permission preserve exact protected destination',
    (tester) async {
      await tester.pumpWidget(
        const OnboardingPreviewApp(startPermissions: true),
      );
      await tester.pumpAndSettle();
      for (final scenario in PermissionPreviewScenario.values) {
        await tester.scrollUntilVisible(
          button(scenario.label),
          140,
          scrollable: find.byType(Scrollable).last,
        );
        expect(button(scenario.label), findsOneWidget);
      }
      await tap(
        tester,
        button(PermissionPreviewScenario.protectedContext.label),
      );
      await tap(tester, find.text('Essential'));
      await tap(tester, button('Add your vehicle'));
      await tap(tester, button('Sign in'));
      await tap(tester, button('Check location permission'));
      expect(find.text('Location access is off'), findsOneWidget);
      await tap(tester, button('Choose location manually'));
      await tap(tester, button('Cancel'));
      await tap(tester, back);
      expect(
        find.text('Location flow cancelled · originating context retained'),
        findsOneWidget,
      );
      await tap(tester, button('Continue to sign in'));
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
      expect(find.text('Add Vehicle handoff'), findsOneWidget);
      await tap(tester, button('Return to origin'));
      expect(find.text('Selected category: essential'), findsOneWidget);
    },
  );
}
