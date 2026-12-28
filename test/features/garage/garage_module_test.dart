import 'dart:async';

import 'package:bateriku_ui/app/state/confirmed_session.dart';
import 'package:bateriku_ui/app/state/screen_data.dart';
import 'package:bateriku_ui/app/state/submission_state.dart';
import 'package:bateriku_ui/features/garage/state/garage_controller.dart';
import 'package:bateriku_ui/home_preview/garage_fixture.dart';
import 'package:bateriku_ui/home_preview/home_fixture.dart';
import 'package:bateriku_ui/home_preview/customer_journey_preview.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_button.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_cards.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_dropdown_field.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_text_field.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_navigation.dart';
import 'package:bateriku_ui/design_system/tokens/bateriku_tokens.dart';
import 'package:bateriku_ui/design_system/assets/bateriku_assets.dart';
import 'package:bateriku_ui/features/garage/garage_reminder_screen.dart';
import 'package:bateriku_ui/features/garage/garage_vehicle_form.dart';
import 'package:bateriku_ui/features/garage/garage_vehicle_success_screen.dart';
import 'package:bateriku_ui/design_system/theme/bateriku_theme.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_navigation_rows.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_otp_preview.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_phone_preview.dart';
import 'package:bateriku_ui/onboarding_preview/onboarding_profile_fixture.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../home/home_dashboard_test.dart' show button, tap;

const account = OnboardingOtpFixture.accountId;
const otherAccount = OnboardingProfileFixture.accountId;
const draft = (
  plate: 'TEST 1234',
  make: 'Proton',
  model: 'S70',
  year: '2026',
  variant: 'SS11',
  fuel: 'Petrol',
  colour: 'Blue',
  mileage: 10000,
);

GarageFixture fixture(GaragePreviewScenario scenario) =>
    GarageFixture(HomePreviewScenario.multiple, scenario);

Future<void> launch(
  WidgetTester tester, {
  HomePreviewScenario home = HomePreviewScenario.returning,
  GaragePreviewScenario garage = GaragePreviewScenario.standard,
}) async {
  await tester.pumpWidget(
    CustomerJourneyPreviewApp(scenario: home, garageScenario: garage),
  );
  await tester.pumpAndSettle();
  await tap(tester, find.text('My Garage'));
}

Finder dropdown(String label) => find.byWidgetPredicate(
  (w) => w is BaterikuDropdownField<String> && w.label == label,
);
Finder field(String label) =>
    find.byWidgetPredicate((w) => w is BaterikuTextField && w.label == label);
Future<void> choose(WidgetTester tester, String label, String option) async {
  await tap(tester, dropdown(label));
  await tap(tester, find.text(option).last);
}

Future<void> type(WidgetTester tester, String label, String value) async {
  final target = find.descendant(
    of: field(label),
    matching: find.byType(TextField),
  );
  await tester.ensureVisible(target);
  await tester.enterText(target, value);
  await tester.pumpAndSettle();
}

class _PendingGarageSave extends GarageFixture {
  _PendingGarageSave()
    : super(HomePreviewScenario.returning, GaragePreviewScenario.source);

  final response = Completer<void>();
  int submissions = 0;

  @override
  Future<SubmissionOutcome<GarageWriteResult>> submit(
    GarageAttempt attempt,
    String account,
  ) async {
    submissions++;
    await response.future;
    return super.submit(attempt, account);
  }
}

void main() {
  test(
    'GAR-02 normalized same-account duplicates and account isolation',
    () async {
      final repo = fixture(GaragePreviewScenario.standard);
      final duplicate = await repo.submit((
        id: 1,
        change: const SaveGarageVehicle((
          plate: 'vke4821',
          make: 'Honda',
          model: 'City',
          year: '2026',
          variant: null,
          fuel: 'Petrol',
          colour: null,
          mileage: null,
        )),
      ), account);
      expect((duplicate as SubmissionConfirmed).value, isA<GarageDuplicate>());
      final other = await repo.submit((
        id: 1,
        change: const SaveGarageVehicle((
          plate: 'VKE 4821',
          make: 'Honda',
          model: 'City',
          year: '2026',
          variant: null,
          fuel: 'Petrol',
          colour: null,
          mileage: null,
        )),
      ), otherAccount);
      final created = (other as SubmissionConfirmed).value as GarageSaved;
      expect(created.vehicle.id, isNot(GarageFixture.honda.id));
      expect(repo.record(created.vehicle.id, account), isNull);
      expect(
        await repo.readHistory(created.vehicle.id, account),
        isA<ReadFailed>(),
      );
      expect(
        await repo.readWarranty(created.vehicle.id, account),
        isA<ReadFailed>(),
      );
    },
  );

  test('GAR-05 uncertain save reconciles original attempt and retry does not duplicate', () async {
    final repo = fixture(GaragePreviewScenario.uncertain);
    const attempt = (id: 1, change: SaveGarageVehicle(draft));
    expect(await repo.submit(attempt, account), isA<SubmissionUncertain>());
    final result = await repo.reconcile(
      attempt,
      account,
    ) as SubmissionConfirmed<GarageWriteResult>;
    expect(result.value, isA<GarageSaved>());
    expect(
      (await repo.submit(attempt, account) as SubmissionConfirmed).value,
      same(result.value),
    );
    expect(repo.records(account).length, 3);
  });

  test('GAR-05 definite failure permits retry of original attempt', () async {
    final repo = fixture(GaragePreviewScenario.saveFailure);
    const attempt = (id: 1, change: SaveGarageVehicle(draft));
    expect(await repo.submit(attempt, account), isA<SubmissionRetryAllowed>());
    expect(repo.records(account).length, 2);
    expect(await repo.submit(attempt, account), isA<SubmissionConfirmed>());
    expect(repo.records(account).length, 3);
  });

  test('GAR-06 edit preserves ID; GAR-08 confirmed removal preserves history and chooses remaining primary', () async {
    final repo = fixture(GaragePreviewScenario.removalFailure);
    final home = HomeFixture(HomePreviewScenario.multiple);
    repo.bookingHistory = home.records;
    final id = GarageFixture.honda.id;
    const update = SaveGarageVehicle(draft, vehicleId: 'fixture-honda');
    expect(
      await repo.submit((id: 1, change: update), account),
      isA<SubmissionConfirmed>(),
    );
    expect(repo.record(id, account)!.draft, draft);
    final before = await repo.readHistory(
      id,
      account,
    ) as ReadValue<List<GarageHistoryItem>>;
    final removal = (id: 2, change: RemoveGarageVehicle(id));
    expect(await repo.submit(removal, account), isA<SubmissionRetryAllowed>());
    expect(repo.record(id, account), isNotNull);
    expect(await repo.submit(removal, account), isA<SubmissionConfirmed>());
    expect(repo.record(id, account), isNull);
    expect(repo.homeVehicles(account).defaultId, GarageFixture.myvi.id);
    expect(
      (await repo.readHistory(id, account) as ReadValue).value,
      before.value,
    );
    expect(await repo.readHistory(id, otherAccount), isA<ReadFailed>());
  });

  test('GAR-09/10 reminder failure and independent schedules', () async {
    final repo = fixture(GaragePreviewScenario.reminderFailure);
    final date = DateTime(2026, 12, 20);
    final reminders = [
      (
        kind: GarageReminderKind.service,
        description: 'Engine oil',
        date: date,
        mileage: 120000,
      ),
      (
        kind: GarageReminderKind.roadTax,
        description: 'Road tax',
        date: date,
        mileage: null,
      ),
      (
        kind: GarageReminderKind.insurance,
        description: 'Insurance',
        date: date.add(const Duration(days: 5)),
        mileage: null,
      ),
    ];
    for (var i = 0; i < reminders.length; i++) {
      final attempt = (
        id: i + 1,
        change: SaveGarageReminder(GarageFixture.honda.id, reminders[i]),
      );
      if (i == 0) {
        expect(
          await repo.submit(attempt, account),
          isA<SubmissionRetryAllowed>(),
        );
      }
      expect(await repo.submit(attempt, account), isA<SubmissionConfirmed>());
    }
    expect(repo.record(GarageFixture.honda.id, account)!.reminders.length, 3);
    expect(repo.records(otherAccount), isEmpty);
  });

  test(
    'GAR-01 session replacement clears previous read and pending write',
    () async {
      final session = ConfirmedSession(accountId: account);
      final repo = fixture(GaragePreviewScenario.loading);
      final controller = GarageController(session: session, repository: repo);
      addTearDown(() {
        controller.dispose();
        session.dispose();
      });
      final pending = controller.load();
      session.replace(otherAccount);
      await pending;
      await controller.load();
      expect(controller.currentVehicles, isEmpty);
      expect(controller.vehicles.state.phase, ReadPhase.empty);
      session.replace(null);
      expect(controller.currentVehicles, isEmpty);
    },
  );

  testWidgets(
    'GAR-03 source list and registration search distinguish no results and clear',
    (tester) async {
      await launch(tester, garage: GaragePreviewScenario.source);
      expect(find.text('Proton S70'), findsOneWidget);
      await type(tester, 'Search registration', 'abc1234521');
      expect(find.text('Proton S70'), findsNothing);
      expect(find.text('Proton eMas 5 Mk1'), findsOneWidget);
      await type(tester, 'Search registration', 'ZZQ9999');
      expect(find.text('No vehicle found'), findsOneWidget);
      await tap(tester, button('Clear search'));
      expect(find.text('Proton S70'), findsOneWidget);
    },
  );

  for (final scenario in [
    HomePreviewScenario.guest,
    HomePreviewScenario.noVehicle,
  ]) {
    testWidgets(
      'GAR-03 ${scenario.name} empty list uses approved Garage artwork',
      (tester) async {
        await launch(tester, home: scenario);
        expect(find.text('Your vehicles, in one place'), findsOneWidget);
        expect(
          find.byWidgetPredicate(
            (w) =>
                w is SvgPicture &&
                w.bytesLoader is SvgAssetLoader &&
                (w.bytesLoader as SvgAssetLoader).assetName ==
                    BaterikuAssets.emptyOrdersIllustration,
          ),
          findsOneWidget,
        );
        expect(field('Search registration'), findsOneWidget);
        expect(button('+ Add Vehicle'), findsOneWidget);
        expect(
          button('Sign in'),
          scenario == HomePreviewScenario.guest ? findsOneWidget : findsNothing,
        );
        await type(tester, 'Search registration', 'ZZQ9999');
        expect(find.text('No vehicle found'), findsOneWidget);
        expect(find.text('Your vehicles, in one place'), findsNothing);
        await tap(tester, button('Clear search'));
        expect(find.text('Your vehicles, in one place'), findsOneWidget);
      },
    );
  }

  testWidgets(
    'GAR-04 catalogue retry, dependent fields, validation and recognized EV',
    (tester) async {
      await launch(tester, garage: GaragePreviewScenario.catalogueUnavailable);
      await tap(tester, button('+ Add Vehicle'));
      expect(
        tester
            .widget<BaterikuDropdownField<String>>(dropdown('Model *'))
            .placeholder,
        'Choose a manufacturer first',
      );
      expect(
        tester
            .widget<BaterikuDropdownField<String>>(dropdown('Year *'))
            .onChanged,
        isNull,
      );
      await type(tester, 'Plate number *', '???');
      expect(
        find.text('Enter a valid plate number, for example VKE 4821.'),
        findsOneWidget,
      );
      await type(tester, 'Plate number *', 'TEST1234');
      await tap(tester, button('Try again'));
      final make = dropdown('Manufacturer *');
      await tester.ensureVisible(make);
      await tester.pumpAndSettle();
      final stationary = [
        for (final label in [
          'Manufacturer *',
          'Model *',
          'Year *',
          'Variant (optional)',
          'Fuel Type (optional)',
        ])
          dropdown(label),
        button('Save Vehicle'),
        button('Cancel'),
      ];
      final bounds = stationary.map(tester.getRect).toList();
      await tap(tester, make);
      expect(stationary.map(tester.getRect).toList(), bounds);
      await tap(tester, find.text('Proton').last);
      await choose(tester, 'Model *', 'eMas 5 Mk1');
      await choose(tester, 'Year *', '2026');
      await choose(tester, 'Fuel Type (optional)', 'EV');
      expect(
        tester.widget<BaterikuButton>(button('Save Vehicle')).onPressed,
        isNotNull,
      );
      await choose(tester, 'Manufacturer *', 'Honda');
      expect(
        tester.widget<BaterikuButton>(button('Save Vehicle')).onPressed,
        isNull,
      );
    },
  );

  testWidgets(
    'GAR-05 duplicate keeps entered fields and permits a corrected plate',
    (tester) async {
      await launch(tester, garage: GaragePreviewScenario.source);
      await type(tester, 'Search registration', 'ABS12345');
      await tester.scrollUntilVisible(
        button('+ Add Vehicle'),
        -160,
        scrollable: find.byType(Scrollable).first,
      );
      await tap(tester, button('+ Add Vehicle'));
      await type(tester, 'Plate number *', 'ABS12345');
      await choose(tester, 'Manufacturer *', 'Proton');
      await choose(tester, 'Model *', 'S70');
      await choose(tester, 'Year *', '2026');
      await tap(tester, button('Save Vehicle'));
      expect(find.text('This plate is already in My Garage.'), findsWidgets);
      expect(
        tester
            .widget<BaterikuTextField>(field('Plate number *'))
            .controller!
            .text,
        'ABS12345',
      );
      expect(
        tester.widget<BaterikuDropdownField<String>>(dropdown('Model *')).value,
        'S70',
      );
      expect(
        tester.getRect(button('View existing vehicle')).top,
        lessThan(tester.getRect(button('Use a different plate')).top),
      );
      tester.view.physicalSize = const Size(320, 680);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tap(tester, button('Use a different plate'));
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<BaterikuTextField>(field('Plate number *'))
            .controller!
            .text,
        isEmpty,
      );
      expect(
        tester
            .widget<BaterikuTextField>(field('Plate number *'))
            .focusNode!
            .hasFocus,
        isTrue,
      );
      expect(
        tester.widget<BaterikuDropdownField<String>>(dropdown('Year *')).value,
        '2026',
      );
      expect(
        tester.widget<BaterikuButton>(button('Save Vehicle')).onPressed,
        isNull,
      );
      await type(tester, 'Plate number *', 'TEST1234');
      await tap(tester, button('Save Vehicle'));
      expect(find.text('Vehicle added successfully'), findsOneWidget);
      await tap(tester, button('Done'));
      expect(find.text('TEST1234').hitTestable(), findsOneWidget);
      await tester.scrollUntilVisible(
        field('Search registration'),
        -240,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        tester
            .widget<BaterikuTextField>(field('Search registration'))
            .controller!
            .text,
        isEmpty,
      );
      expect(find.text('Vehicle Details'), findsNothing);
    },
  );

  testWidgets(
    'GAR-05 duplicate existing action opens the exact vehicle with shared detail tabs',
    (tester) async {
      await launch(tester, garage: GaragePreviewScenario.source);
      await tap(tester, button('+ Add Vehicle'));
      await type(tester, 'Plate number *', 'ABS12345');
      await choose(tester, 'Manufacturer *', 'Proton');
      await choose(tester, 'Model *', 'S70');
      await choose(tester, 'Year *', '2026');
      await tap(tester, button('Save Vehicle'));
      await tap(tester, button('View existing vehicle'));
      expect(find.text('Vehicle Details'), findsOneWidget);
      expect(find.text('ABS12345 · Proton S70'), findsOneWidget);
      final tab = tester.widget<BaterikuTab>(
        find.byWidgetPredicate(
          (w) => w is BaterikuTab && w.label == 'Vehicle Info',
        ),
      );
      expect(tab.variant, BaterikuTabVariant.shared);
      expect(tab.selected, isTrue);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('2 vehicles'), findsOneWidget);
    },
  );

  testWidgets('GAR-05 save new vehicle and Home projection updates', (
    tester,
  ) async {
    await launch(
      tester,
      home: HomePreviewScenario.noVehicle,
      garage: GaragePreviewScenario.offlineCached,
    );
    await tap(tester, button('+ Add Vehicle'));
    await type(tester, 'Plate number *', 'TEST1234');
    await choose(tester, 'Manufacturer *', 'Proton');
    await choose(tester, 'Model *', 'S70');
    await choose(tester, 'Year *', '2026');
    await choose(tester, 'Variant (optional)', 'SS11');
    await choose(tester, 'Fuel Type (optional)', 'Petrol');
    await tap(tester, button('No colour selected'));
    await tap(tester, find.text('Blue'));
    await tap(tester, button('Apply colour'));
    await tap(tester, button('Save Vehicle'));
    final title = find.text('Vehicle added successfully');
    expect(title, findsOneWidget);
    expect(find.byType(GarageVehicleSuccessScreen), findsOneWidget);
    final illustration = find.byWidgetPredicate(
      (w) =>
          w is SvgPicture &&
          w.bytesLoader is SvgAssetLoader &&
          (w.bytesLoader as SvgAssetLoader).assetName ==
              BaterikuAssets.successIllustration,
    );
    expect(tester.getSize(illustration), const Size(120, 120));
    expect(
      tester.getRect(illustration).center.dx,
      closeTo(tester.getRect(button('Done')).center.dx, .01),
    );
    expect(tester.widget<Text>(title).style!.fontSize, 24);
    expect(tester.widget<Text>(title).style!.fontWeight, FontWeight.w600);
    expect(tester.widget<Text>(title).textAlign, TextAlign.center);
    final rows = tester.widgetList<BaterikuSummaryRow>(
      find.byType(BaterikuSummaryRow),
    );
    expect(
      {for (final row in rows) row.label: row.amount},
      {
        'Registration number': 'TEST1234',
        'Manufacturer': 'Proton',
        'Model': 'S70',
        'Year': '2026',
        'Variant': 'SS11',
        'Fuel type': 'Petrol',
        'Colour': 'Blue',
      },
    );
    expect(
      tester.widget<BaterikuButton>(button('Done')).variant,
      ButtonVariant.primary,
    );
    expect(tester.getSize(button('Done')).height, 52);
    expect(button('Save Vehicle'), findsNothing);
    tester.view.physicalSize = const Size(320, 680);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tap(tester, button('Done'));
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
    await tester.pumpAndSettle();
    expect(find.text('Vehicle Details'), findsNothing);
    expect(find.text('TEST1234').hitTestable(), findsOneWidget);
    expect(find.text('1 vehicle'), findsOneWidget);
    await tap(tester, find.text('Home'));
    expect(find.text('Proton S70 · TEST1234'), findsOneWidget);
  });

  testWidgets(
    'GAR-05 Home Add Vehicle Done opens the Garage list with the confirmed vehicle',
    (tester) async {
      await tester.pumpWidget(
        const CustomerJourneyPreviewApp(
          scenario: HomePreviewScenario.noVehicle,
        ),
      );
      await tester.pumpAndSettle();
      await tap(tester, find.text('No vehicle added'));
      await type(tester, 'Plate number *', 'TEST5678');
      await choose(tester, 'Manufacturer *', 'Proton');
      await choose(tester, 'Model *', 'S70');
      await choose(tester, 'Year *', '2026');
      await tap(tester, button('Save Vehicle'));
      expect(find.text('Vehicle added successfully'), findsOneWidget);
      await tap(tester, button('Done'));
      expect(find.text('TEST5678').hitTestable(), findsOneWidget);
      expect(button('Save Vehicle'), findsNothing);
      expect(find.text('1 vehicle'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Proton S70 · TEST5678'), findsOneWidget);
    },
  );

  testWidgets(
    'GAR-06 Save changes requires meaningful valid edits and disables on restoration',
    (tester) async {
      await launch(tester, garage: GaragePreviewScenario.source);
      await tap(tester, find.text('Proton S70'));
      await tap(tester, button('Edit vehicle'));

      void expectSaveEnabled(bool enabled) {
        final save = tester.widget<BaterikuButton>(button('Save changes'));
        expect(save.variant, ButtonVariant.primary);
        expect(save.onPressed != null, enabled);
        expect(save.isLoading, isFalse);
      }

      expectSaveEnabled(false);
      await tap(
        tester,
        find.descendant(
          of: field('Plate number *'),
          matching: find.byType(TextField),
        ),
      );
      expectSaveEnabled(false);
      await tap(tester, dropdown('Manufacturer *'));
      expectSaveEnabled(false);
      await tap(tester, find.text('Proton').last);
      expectSaveEnabled(false);

      await type(tester, 'Plate number *', ' abs 12345 ');
      expectSaveEnabled(false);
      await type(tester, 'Plate number *', 'TEST5678');
      expectSaveEnabled(true);
      await type(tester, 'Plate number *', '???');
      expectSaveEnabled(false);
      expect(
        find.text('Enter a valid plate number, for example VKE 4821.'),
        findsOneWidget,
      );
      await type(tester, 'Plate number *', '');
      expectSaveEnabled(false);
      await type(tester, 'Plate number *', 'ABS12345');
      expectSaveEnabled(false);

      await choose(tester, 'Manufacturer *', 'Honda');
      expectSaveEnabled(false);
      await choose(tester, 'Model *', 'City');
      await choose(tester, 'Year *', '2026');
      expectSaveEnabled(true);
      await choose(tester, 'Manufacturer *', 'Proton');
      await choose(tester, 'Model *', 'S70');
      await choose(tester, 'Year *', '2026');
      // Required fields match again, but the dependent optional fields cleared.
      expectSaveEnabled(true);
      await choose(tester, 'Variant (optional)', 'SS11');
      expectSaveEnabled(true);
      await choose(tester, 'Fuel Type (optional)', 'Petrol');
      expectSaveEnabled(false);

      await tap(tester, button('Blue'));
      await tap(tester, button('Cancel'));
      expectSaveEnabled(false);
      await tap(tester, button('Blue'));
      await tap(tester, find.text('Grey'));
      await tap(tester, button('Apply colour'));
      expectSaveEnabled(true);
      await tap(tester, button('Grey'));
      await tap(tester, button('Clear colour'));
      expectSaveEnabled(true);
      await tap(tester, button('No colour selected'));
      await tap(tester, find.text('Blue'));
      await tap(tester, button('Apply colour'));
      expectSaveEnabled(false);

      await type(tester, 'Mileage (optional)', '12000');
      expectSaveEnabled(true);
      await type(tester, 'Mileage (optional)', '-1');
      expectSaveEnabled(false);
      await type(tester, 'Mileage (optional)', '');
      expectSaveEnabled(false);
      await tap(tester, button('Save changes'));
      expect(find.byType(GarageVehicleSuccessScreen), findsNothing);
      await tap(tester, button('Cancel'));
      expect(find.text('ABS12345 · Proton S70'), findsOneWidget);
    },
  );

  testWidgets(
    'GAR-06 normalized mileage and repeated pending activation preserve the confirmed edit',
    (tester) async {
      final session = ConfirmedSession(accountId: account);
      final repository = _PendingGarageSave();
      final controller = GarageController(
        session: session,
        repository: repository,
      );
      addTearDown(() {
        controller.dispose();
        session.dispose();
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: BaterikuTheme.verifiedLight,
          home: GarageVehicleForm(
            controller: controller,
            existing: GarageFixture.ev,
            onAuthenticate: () async => false,
            onSaved: (_) {},
            onChanged: () {},
            onOpenExisting: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<BaterikuButton>(button('Save changes')).onPressed,
        isNull,
      );
      await type(tester, 'Mileage (optional)', '0120000');
      expect(
        tester.widget<BaterikuButton>(button('Save changes')).onPressed,
        isNull,
      );
      await type(tester, 'Mileage (optional)', '120001');
      final submit = tester
          .widget<BaterikuButton>(button('Save changes'))
          .onPressed!;
      submit();
      submit();
      await tester.pump();
      final pending = tester.widget<BaterikuButton>(button('Save changes'));
      expect(pending.isLoading, isTrue);
      expect(pending.onPressed, isNull);
      expect(tester.widget<BaterikuButton>(button('Cancel')).onPressed, isNull);
      expect(repository.submissions, 1);
      expect(find.byType(GarageVehicleSuccessScreen), findsNothing);
      repository.response.complete();
      await tester.pumpAndSettle();
      expect(find.text('Vehicle details updated'), findsOneWidget);
      expect(
        repository.record(GarageFixture.ev.id, account)!.draft.mileage,
        120001,
      );
      expect(repository.submissions, 1);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'GAR-06 confirmed edit shares the Add success layout and returns updated details',
    (tester) async {
      await launch(tester, garage: GaragePreviewScenario.source);
      await tap(tester, find.text('Proton S70'));
      await tap(tester, button('Edit vehicle'));
      await type(tester, 'Plate number *', 'TEST5678');
      await type(tester, 'Mileage (optional)', '12000');
      expect(find.byType(GarageVehicleSuccessScreen), findsNothing);
      await tap(tester, button('Save changes'));

      final confirmation = find.byType(GarageVehicleSuccessScreen);
      expect(confirmation, findsOneWidget);
      expect(
        tester.widget<GarageVehicleSuccessScreen>(confirmation).vehicle.id,
        GarageFixture.proton.id,
      );
      final title = find.text('Vehicle details updated');
      final message = find.text('Your changes have been saved successfully.');
      expect(title, findsOneWidget);
      expect(message, findsOneWidget);
      expect(tester.widget<Text>(title).style!.fontSize, 24);
      expect(tester.widget<Text>(title).style!.fontWeight, FontWeight.w600);
      expect(tester.widget<Text>(title).textAlign, TextAlign.center);
      expect(tester.widget<Text>(message).textAlign, TextAlign.center);
      final illustration = find.byWidgetPredicate(
        (w) =>
            w is SvgPicture &&
            w.bytesLoader is SvgAssetLoader &&
            (w.bytesLoader as SvgAssetLoader).assetName ==
                BaterikuAssets.successIllustration,
      );
      expect(tester.getSize(illustration), const Size(120, 120));
      expect(
        tester.getRect(illustration).center.dx,
        closeTo(tester.getRect(button('Done')).center.dx, .01),
      );
      final rows = tester.widgetList<BaterikuSummaryRow>(
        find.byType(BaterikuSummaryRow),
      );
      expect(
        {for (final row in rows) row.label: row.amount},
        {
          'Registration number': 'TEST5678',
          'Manufacturer': 'Proton',
          'Model': 'S70',
          'Year': '2026',
          'Variant': 'SS11',
          'Fuel type': 'Petrol',
          'Colour': 'Blue',
          'Mileage': '12,000 km',
        },
      );
      expect(
        tester.widget<BaterikuButton>(button('Done')).variant,
        ButtonVariant.primary,
      );
      expect(tester.getSize(button('Done')).height, 52);
      expect(button('Save changes'), findsNothing);

      tester.view.physicalSize = const Size(320, 680);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tap(tester, button('Done'));
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      await tester.pumpAndSettle();
      expect(find.text('TEST5678 · Proton S70'), findsOneWidget);
      expect(find.byType(GarageVehicleSuccessScreen), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('TEST5678'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('2 vehicles'), -150);
      expect(find.text('2 vehicles'), findsOneWidget);
      expect(find.text('ABS12345'), findsNothing);
      await tap(tester, find.text('Home'));
      expect(find.text('Proton S70 · TEST5678'), findsOneWidget);
    },
  );

  testWidgets(
    'GAR-06 failed edit retains draft; retry confirms and Back leaves the saved record',
    (tester) async {
      await launch(tester, garage: GaragePreviewScenario.saveFailure);
      await tap(tester, find.bySemanticsLabel('Edit vehicle, VKE 4821'));
      await type(tester, 'Plate number *', 'TEST5678');
      await tap(tester, button('Save changes'));
      expect(find.byType(GarageVehicleSuccessScreen), findsNothing);
      expect(find.text('Couldn’t save vehicle'), findsOneWidget);
      expect(find.text('TEST5678'), findsOneWidget);
      await tap(tester, button('Try again'));
      expect(find.text('Vehicle details updated'), findsOneWidget);
      expect(button('Save changes'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(GarageVehicleSuccessScreen), findsNothing);
      expect(button('Save changes'), findsNothing);
      expect(find.text('TEST5678'), findsOneWidget);
      expect(find.text('1 vehicle'), findsOneWidget);
      await tap(tester, find.text('Honda City'));
      expect(find.text('TEST5678 · Honda City'), findsOneWidget);
    },
  );

  testWidgets(
    'Garage Add and Edit cancel use the approved Ghost hierarchy and keep saved data',
    (tester) async {
      await launch(tester, garage: GaragePreviewScenario.source);

      void verifyActions(String saveLabel) {
        final cancel = button('Cancel');
        final save = button(saveLabel);
        expect(
          tester.widget<BaterikuButton>(cancel).variant,
          ButtonVariant.ghost,
        );
        expect(
          find.descendant(of: cancel, matching: find.text('→')),
          findsNothing,
        );
        expect(
          tester.getRect(find.text('Cancel')).center.dx,
          closeTo(tester.getRect(cancel).center.dx, .01),
        );
        expect(
          tester.widget<BaterikuButton>(save).variant,
          ButtonVariant.primary,
        );
        final style = tester
            .widget<TextButton>(
              find.descendant(of: cancel, matching: find.byType(TextButton)),
            )
            .style!;
        expect(style.backgroundColor!.resolve({}), Colors.transparent);
        expect(style.side!.resolve({}), BorderSide.none);
        expect(
          style.foregroundColor!.resolve({}),
          BaterikuSemanticColors.surfaceAssistance,
        );
        final textStyle = style.textStyle!.resolve({})!;
        expect(textStyle.fontSize, 16);
        expect(textStyle.height, closeTo(20 / 16, 0.000001));
        expect(textStyle.fontWeight, FontWeight.w600);
        expect(
          style.backgroundColor!.resolve({WidgetState.pressed}),
          BaterikuSemanticColors.surfaceSoft,
        );
        expect(
          style.textStyle!.resolve({WidgetState.pressed})!.fontWeight,
          FontWeight.w400,
        );
        expect(
          style.foregroundColor!.resolve({WidgetState.disabled}),
          BaterikuSemanticColors.textSecondary,
        );
        final saveRect = tester.getRect(save);
        final cancelRect = tester.getRect(cancel);
        expect(cancelRect.height, 52);
        expect(cancelRect.width, saveRect.width);
        expect(cancelRect.left, saveRect.left);
        expect(cancelRect.top - saveRect.bottom, 16);
      }

      await tap(tester, button('+ Add Vehicle'));
      verifyActions('Save Vehicle');
      expect(
        tester.widget<BaterikuButton>(button('Save Vehicle')).onPressed,
        isNull,
      );
      await type(tester, 'Plate number *', 'TEST1234');
      await tap(tester, button('Cancel'));
      expect(find.text('2 vehicles'), findsOneWidget);
      expect(find.text('TEST1234'), findsNothing);

      await tap(tester, find.text('Proton S70'));
      await tap(tester, button('Edit vehicle'));
      verifyActions('Save changes');
      await type(tester, 'Plate number *', 'TEST5678');
      await tap(tester, button('Cancel'));
      expect(find.text('ABS12345 · Proton S70'), findsOneWidget);
      expect(find.text('TEST5678'), findsNothing);
    },
  );

  testWidgets('GAR-08 removal Cancel keeps exact vehicle', (tester) async {
    await launch(tester);
    await tap(tester, find.text('Honda City'));
    await tester.ensureVisible(button('Remove vehicle'));
    await tester.pumpAndSettle();
    await tap(tester, button('Remove vehicle'));
    expect(find.text('Remove this vehicle from your Garage?'), findsOneWidget);
    await tap(tester, button('Cancel'));
    expect(find.text('Vehicle Details'), findsOneWidget);
    expect(find.text('VKE 4821 · Honda City'), findsOneWidget);
  });

  testWidgets(
    'GAR-01 guest draft reuses sign-in, resumes review and saves only on confirmation',
    (tester) async {
      await launch(tester, home: HomePreviewScenario.guest);
      await tap(tester, button('+ Add Vehicle'));
      await type(tester, 'Plate number *', 'TEST1234');
      await choose(tester, 'Manufacturer *', 'Proton');
      await choose(tester, 'Model *', 'S70');
      await choose(tester, 'Year *', '2026');
      await tap(tester, button('Save Vehicle'));
      await tap(tester, button('Sign in'));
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
      expect(find.text('Review vehicle draft'), findsOneWidget);
      expect(find.text('TEST1234'), findsOneWidget);
      await tap(tester, button('Save Vehicle'));
      expect(find.text('Vehicle added successfully'), findsOneWidget);
    },
  );
  testWidgets('GAR-09 reminder date cancellation and date plus mileage save', (
    tester,
  ) async {
    await launch(tester);
    await tap(tester, find.text('Honda City'));
    await tap(
      tester,
      find.byWidgetPredicate(
        (w) => w is BaterikuSettingsRow && w.title == 'Service Reminder',
      ),
    );
    await type(tester, 'Service description', 'Workshop check');
    await tap(tester, find.text('Select a date'));
    expect(find.byType(GarageDatePicker), findsOneWidget);
    await tap(tester, button('Cancel'));
    expect(find.text('Select a date'), findsOneWidget);
    await tap(tester, find.text('Select a date'));
    await tap(tester, button('Confirm date'));
    expect(find.text('23 Nov 2026'), findsOneWidget);
    await type(tester, 'Service at mileage reading', '125000');
    await tap(tester, button('Save reminder'));
    expect(find.text('Reminder saved'), findsWidgets);
    await tap(tester, button('Back to Vehicle Info'));
    await tap(
      tester,
      find.byWidgetPredicate(
        (w) => w is BaterikuSettingsRow && w.title == 'Saved reminders',
      ),
    );
    expect(find.text('Workshop check'), findsOneWidget);
    expect(find.text('125,000 km'), findsOneWidget);
  });

  testWidgets(
    'GAR-10 renewal controls adapt to compact enlarged text and keep the chosen type',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await launch(tester, garage: GaragePreviewScenario.source);
      await tap(tester, find.text('Proton S70'));
      await tap(
        tester,
        find.byWidgetPredicate(
          (w) => w is BaterikuSettingsRow && w.title == 'Renewal Reminder',
        ),
      );
      expect(
        tester.getRect(find.text('Road tax')).top,
        closeTo(tester.getRect(find.text('Insurance')).top, 1),
      );
      await tap(tester, find.text('Insurance'));
      await tap(tester, find.text('Select a date'));
      await tap(tester, button('Confirm date'));
      expect(find.text('23 Nov 2026'), findsNWidgets(2));
      expect(find.text('Reminder starts'), findsOneWidget);
      tester.view.physicalSize = const Size(320, 680);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.text('Insurance')).top,
        greaterThan(tester.getRect(find.text('Road tax')).top),
      );
      await tap(tester, button('Save reminder'));
      expect(find.text('Reminder saved'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'GAR-11 booking prepopulates selected ID and Cancel restores exact detail',
    (tester) async {
      await launch(tester, garage: GaragePreviewScenario.source);
      await tap(tester, find.text('Proton S70'));
      await tap(tester, button('Book a Service'));
      expect(
        tester.widget<BaterikuDropdownField<String>>(dropdown('Vehicle')).value,
        GarageFixture.proton.id,
      );
      await choose(tester, 'Service', 'Battery replacement');
      await tap(tester, button('Continue'));
      expect(find.text('ABS12345'), findsOneWidget);
      await tap(tester, button('Cancel booking'));
      expect(find.text('Vehicle Details'), findsOneWidget);
      expect(find.text('ABS12345 · Proton S70'), findsOneWidget);
    },
  );

  testWidgets(
    'GAR-07 history uses original source record and warranty Back restores vehicle',
    (tester) async {
      await launch(tester, garage: GaragePreviewScenario.source);
      await tap(tester, find.text('Proton S70'));
      await tap(tester, find.text('Booking History'));
      expect(find.text('Periodical Service'), findsOneWidget);
      await tap(tester, button('View details'));
      expect(find.text('Periodical Service'), findsWidgets);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tap(tester, find.text('Vehicle Info'));
      await tap(
        tester,
        find.byWidgetPredicate(
          (w) => w is BaterikuShortcutRow && w.title == 'Battery warranty',
        ),
      );
      expect(find.text('Active warranty'), findsOneWidget);
      await tap(tester, button('Back to vehicle'));
      expect(find.text('Vehicle Details'), findsOneWidget);
    },
  );

  testWidgets(
    'GAR-13 compact enlarged search, forms, detail and footer remain reachable',
    (tester) async {
      tester.view.physicalSize = const Size(320, 680);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await launch(tester);
      expect(tester.takeException(), isNull);
      await tap(tester, button('+ Add Vehicle'));
      await type(tester, 'Plate number *', 'TEST1234');
      expect(tester.takeException(), isNull);
      await tap(tester, button('Cancel'));
      await tap(tester, find.text('Honda City'));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'GAR-03 offline retained list is read-only until acknowledged refresh',
    (tester) async {
      await launch(tester, garage: GaragePreviewScenario.offlineCached);
      await tester.drag(find.byType(ListView).first, const Offset(0, 300));
      await tester.pumpAndSettle();
      expect(find.text('You’re offline'), findsOneWidget);
      expect(
        tester.widget<BaterikuButton>(button('Book a Service')).onPressed,
        isNull,
      );
      expect(
        tester.widget<BaterikuButton>(button('+ Add Vehicle')).onPressed,
        isNull,
      );
      await tap(tester, button('Try again'));
      expect(
        tester.widget<BaterikuButton>(button('Book a Service')).onPressed,
        isNotNull,
      );
    },
  );

  test(
    'GAR-09 date-only, mileage-only and both are independent confirmed writes',
    () async {
      final repo = fixture(GaragePreviewScenario.standard);
      for (final (index, date, mileage) in [
        (1, DateTime(2026, 12, 15), null),
        (2, null, 125000),
        (3, DateTime(2026, 12, 15), 125000),
      ]) {
        final reminder = (
          kind: GarageReminderKind.service,
          description: 'Workshop check',
          date: date,
          mileage: mileage,
        );
        expect(
          await repo.submit((
            id: index,
            change: SaveGarageReminder(GarageFixture.honda.id, reminder),
          ), account),
          isA<SubmissionConfirmed>(),
        );
        expect(
          repo
              .record(GarageFixture.honda.id, account)!
              .reminders[GarageReminderKind.service],
          reminder,
        );
      }
    },
  );

  testWidgets(
    'GAR-14 observer records a single confirmation and never accepts input fields',
    (tester) async {
      final events = <GarageEvent>[];
      await tester.pumpWidget(
        CustomerJourneyPreviewApp(
          scenario: HomePreviewScenario.noVehicle,
          garageScenario: GaragePreviewScenario.uncertain,
          garageEvents: GarageEvents(events.add),
        ),
      );
      await tester.pumpAndSettle();
      await tap(tester, find.text('My Garage'));
      await tap(tester, button('+ Add Vehicle'));
      await type(tester, 'Plate number *', 'TEST1234');
      await choose(tester, 'Manufacturer *', 'Proton');
      await choose(tester, 'Model *', 'S70');
      await choose(tester, 'Year *', '2026');
      await tap(tester, button('Save Vehicle'));
      expect(events, [GarageEvent.enteredForm]);
      expect(find.text('Vehicle added successfully'), findsNothing);
      await tap(tester, button('Check status'));
      expect(events, [GarageEvent.enteredForm, GarageEvent.confirmedSave]);
      expect(find.text('Vehicle added successfully'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Vehicle added successfully'), findsNothing);
      expect(button('Save Vehicle'), findsNothing);
      expect(find.text('1 vehicle'), findsOneWidget);
      expect(events, [GarageEvent.enteredForm, GarageEvent.confirmedSave]);
    },
  );
}
