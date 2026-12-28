import 'dart:async';

import 'package:bateriku_ui/app/navigation/app_navigation_controller.dart';
import 'package:bateriku_ui/app/navigation/app_route.dart';
import 'package:bateriku_ui/app/state/confirmed_session.dart';
import 'package:bateriku_ui/features/onboarding/state/onboarding_protected_controller.dart';
import 'package:flutter_test/flutter_test.dart';

const notifications = AppRoute.notifications();
const vehicle = AppRoute.addVehicle();
const booking = AppRoute.batteryPurchase((
  draftId: 'fixture-draft',
  vehicleId: 'fixture-vehicle',
));
const record = (
  id: 'fixture-record',
  fulfilment: FulfilmentContext.workshopBooking,
);

void main() {
  late AppNavigationController navigation;
  late ConfirmedSession session;
  late OnboardingProtectedController controller;
  late bool allowed;
  late Completer<RecordAccess> lookup;

  setUp(() {
    allowed = true;
    lookup = Completer();
    navigation = AppNavigationController(
      accessPolicy: (_) => RouteAccess.signInRequired,
      authorizeAction: (_, _) => allowed,
      resolveRecord: (_, _) => lookup.future,
    );
    session = ConfirmedSession();
    controller = OnboardingProtectedController(
      navigation: navigation,
      session: session,
    );
  });

  tearDown(() {
    navigation.dispose();
    session.dispose();
  });

  test(
    'one intent preserves exact route and permitted draft until confirmation',
    () async {
      navigation.updateHomeContext((
        category: HomeCategory.essential,
        vehicleId: 'fixture-vehicle',
        activeBooking: null,
      ));
      expect(
        await navigation.open(booking, returnFocus: 'booking'),
        NavigationOutcome.signInRequired,
      );
      final attempt = controller.activeAttempt!;
      expect(navigation.pendingDestination, booking);
      expect(await navigation.open(notifications), NavigationOutcome.ignored);
      expect(navigation.pendingDestination, booking);
      expect(session.accountId, isNull);
      expect(
        await controller.confirm(attempt, 'account'),
        NavigationOutcome.opened,
      );
      expect(session.accountId, 'account');
      expect(navigation.current.route, booking);
      expect(navigation.pendingDestination, isNull);
      expect(navigation.entries, hasLength(2));
      expect(navigation.back(), isTrue);
      expect(navigation.homeContext.category, HomeCategory.essential);
      expect(navigation.restoration!.focusKey, 'booking');
    },
  );

  test(
    'cancellation clears intent and restores the originating entry and focus',
    () async {
      final origin = navigation.current.id;
      await navigation.open(notifications, returnFocus: 'bell');
      final attempt = controller.activeAttempt!;
      expect(controller.cancel(attempt), isTrue);
      expect(navigation.pendingDestination, isNull);
      expect(navigation.current.id, origin);
      expect(navigation.restoration!.focusKey, 'bell');
      expect(session.accountId, isNull);
      expect(
        await controller.confirm(attempt, 'old'),
        NavigationOutcome.ignored,
      );
    },
  );

  test(
    'cancelled and duplicate replies cannot consume a newer intent',
    () async {
      expect(vehicle, isNot(const AppRoute.garage()));
      await navigation.open(notifications);
      final old = controller.activeAttempt!;
      controller.cancel(old);
      await navigation.open(vehicle);
      final current = controller.activeAttempt!;
      expect(await controller.confirm(old, 'old'), NavigationOutcome.ignored);
      expect(
        await navigation.completeSignIn('old', expectedEntryId: old.entryId),
        NavigationOutcome.ignored,
      );
      expect(navigation.pendingDestination, vehicle);
      expect(
        await controller.confirm(current, 'new'),
        NavigationOutcome.opened,
      );
      final entry = navigation.current.id;
      expect(
        await controller.confirm(current, 'new'),
        NavigationOutcome.ignored,
      );
      expect(navigation.current.id, entry);
      expect(navigation.current.route, vehicle);
      expect(session.version, 1);
    },
  );

  test('confirmed identity does not grant a denied protected action', () async {
    await navigation.open(vehicle);
    final attempt = controller.activeAttempt!;
    allowed = false;
    expect(
      await controller.confirm(attempt, 'account'),
      NavigationOutcome.recovery,
    );
    expect(navigation.current.route, const AppRoute.recovery());
    expect(navigation.pendingDestination, isNull);
    expect(session.accountId, 'account');
  });

  test('record authorization remains mandatory after sign-in', () async {
    await navigation.open(const AppRoute.tracking(record));
    final result = controller.confirm(controller.activeAttempt!, 'account');
    lookup.complete(RecordAccess.unauthorized);
    expect(await result, NavigationOutcome.recovery);
    expect(navigation.current.route.record, isNull);
    expect(navigation.current.route, const AppRoute.recovery());
  });

  test(
    'session expiry clears private Home context and invalidates late lookup',
    () async {
      navigation.updateHomeContext((
        category: HomeCategory.carServices,
        vehicleId: 'private-vehicle',
        activeBooking: record,
      ));
      await navigation.open(const AppRoute.tracking(record));
      final attempt = controller.activeAttempt!;
      final result = controller.confirm(attempt, 'account');
      controller.expireSession();
      lookup.complete(RecordAccess.authorized);
      expect(await result, NavigationOutcome.ignored);
      expect(
        await controller.confirm(attempt, 'account'),
        NavigationOutcome.ignored,
      );
      expect(session.accountId, isNull);
      expect(navigation.accountId, isNull);
      expect(navigation.pendingDestination, isNull);
      expect(navigation.entries, hasLength(1));
      expect(navigation.homeContext, (
        category: HomeCategory.carServices,
        vehicleId: null,
        activeBooking: null,
      ));
    },
  );

  test('session expiry during auth rejects the superseded result', () async {
    await navigation.open(notifications);
    final old = controller.activeAttempt!;
    controller.expireSession();
    await navigation.open(vehicle);
    final attempt = controller.activeAttempt!;
    expect(await controller.confirm(old, 'old'), NavigationOutcome.ignored);
    expect(controller.cancel(old), isFalse);
    expect(await controller.confirm(attempt, 'new'), NavigationOutcome.opened);
    expect(navigation.current.route, vehicle);
  });
}
