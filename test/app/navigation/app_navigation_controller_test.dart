import 'dart:async';

import 'package:bateriku_ui/app/navigation/app_navigation_controller.dart';
import 'package:bateriku_ui/app/navigation/app_route.dart';
import 'package:bateriku_ui/navigation_preview/navigation_fixtures.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppNavigationController navigation;

  setUp(() {
    navigation = NavigationFixtures.createController();
  });

  tearDown(() => navigation.dispose());

  test(
    'both Marketplace entries use a public destination and restore Home',
    () async {
      navigation.updateHomeContext((
        category: HomeCategory.essential,
        vehicleId: 'demo-vehicle',
        activeBooking: null,
      ));
      const route = AppRoute.marketplace();
      expect(
        await navigation.open(route, returnFocus: 'explore'),
        NavigationOutcome.opened,
      );
      final first = navigation.current.route;
      expect(navigation.back(), isTrue);
      expect(navigation.restoration?.focusKey, 'explore');
      expect(navigation.homeContext.category, HomeCategory.essential);
      expect(navigation.homeContext.vehicleId, 'demo-vehicle');

      await navigation.open(
        const AppRoute.marketplace(),
        returnFocus: 'navigation',
      );
      expect(navigation.current.route, first);
      expect(navigation.entries, hasLength(2));
      expect(
        await navigation.open(const AppRoute.marketplace()),
        NavigationOutcome.ignored,
      );
      expect(navigation.entries, hasLength(2));
      navigation.back();
      expect(navigation.restoration?.focusKey, 'navigation');
    },
  );

  test(
    'protected start retains exact permitted vehicle and draft after sign-in',
    () async {
      navigation.updateHomeContext((
        category: HomeCategory.carServices,
        vehicleId: 'demo-vehicle',
        activeBooking: null,
      ));
      const route = AppRoute.batteryPurchase((
        draftId: 'demo-draft',
        vehicleId: 'demo-vehicle',
      ));
      expect(
        await navigation.open(route, returnFocus: 'start-battery'),
        NavigationOutcome.signInRequired,
      );
      expect(navigation.current.route, const AppRoute.signIn());
      expect(navigation.entries, hasLength(2));
      expect(
        await navigation.completeSignIn(NavigationFixtures.accountOne),
        NavigationOutcome.opened,
      );
      expect(navigation.current.route, route);
      expect(navigation.current.route.draft?.draftId, 'demo-draft');
      expect(navigation.entries, hasLength(2));
      navigation.back();
      expect(navigation.current.route, const AppRoute.home());
      expect(navigation.restoration?.focusKey, 'start-battery');
      expect(navigation.homeContext.category, HomeCategory.carServices);
      expect(navigation.homeContext.vehicleId, 'demo-vehicle');
    },
  );

  test(
    'cancelled sign-in returns to its opener and abandons its intent',
    () async {
      navigation.updateHomeContext((
        category: HomeCategory.essential,
        vehicleId: null,
        activeBooking: null,
      ));
      await navigation.open(const AppRoute.marketplace());
      final origin = navigation.current.id;
      await navigation.open(
        const AppRoute.garage(),
        returnFocus: 'protected-entry',
      );
      expect(navigation.current.route, const AppRoute.signIn());
      expect(
        await navigation.open(const AppRoute.account()),
        NavigationOutcome.ignored,
      );
      expect(navigation.back(), isTrue);
      expect(navigation.current.id, origin);
      expect(navigation.restoration?.focusKey, 'protected-entry');
      expect(
        await navigation.completeSignIn(NavigationFixtures.accountOne),
        NavigationOutcome.ignored,
      );
      navigation.back();
      expect(navigation.homeContext.category, HomeCategory.essential);
    },
  );

  test('standalone sign-in returns to the originating entry', () async {
    await navigation.open(const AppRoute.signIn(), returnFocus: 'sign-in');
    expect(
      await navigation.completeSignIn(NavigationFixtures.accountOne),
      NavigationOutcome.opened,
    );
    expect(navigation.entries, hasLength(1));
    expect(navigation.accountId, NavigationFixtures.accountOne);
    expect(navigation.restoration?.focusKey, 'sign-in');
  });

  test(
    'receipt, Home, history and notification converge on one exact record',
    () async {
      navigation.replaceSession(NavigationFixtures.accountOne);
      final record = NavigationFixtures.roadside;
      navigation.updateHomeContext((
        category: HomeCategory.carServices,
        vehicleId: 'demo-vehicle',
        activeBooking: record,
      ));

      await navigation.open(
        AppRoute.tracking(record),
        returnFocus: 'active-booking',
      );
      final destination = navigation.current.route;
      navigation.back();
      expect(navigation.restoration?.focusKey, 'active-booking');

      await navigation.open(AppRoute.receipt(record));
      final receipt = navigation.current.id;
      await navigation.open(
        AppRoute.tracking(record),
        returnFocus: 'track-receipt',
      );
      expect(navigation.current.route, destination);
      navigation.back();
      expect(navigation.current.id, receipt);
      expect(navigation.restoration?.focusKey, 'track-receipt');
      navigation.returnHome();

      await navigation.open(const AppRoute.account());
      await navigation.open(const AppRoute.ordersAndBookings());
      final list = navigation.current.id;
      await navigation.open(
        AppRoute.tracking(record),
        returnFocus: 'history-row',
      );
      expect(navigation.current.route, destination);
      navigation.back();
      expect(navigation.current.id, list);
      expect(navigation.restoration?.focusKey, 'history-row');
      navigation.returnHome();

      await navigation.open(const AppRoute.notifications());
      final inbox = navigation.current.id;
      await navigation.openNotification(
        record,
        returnFocus: 'notification-row',
      );
      expect(navigation.current.route, destination);
      navigation.back();
      expect(navigation.current.id, inbox);
      expect(navigation.restoration?.focusKey, 'notification-row');
      navigation.returnHome();
      expect(navigation.homeContext.activeBooking, record);
    },
  );

  test('fulfilment context distinguishes identical opaque IDs', () async {
    navigation.replaceSession(NavigationFixtures.accountOne);
    expect(NavigationFixtures.roadside.id, NavigationFixtures.workshop.id);
    expect(
      const AppRoute.tracking(NavigationFixtures.roadside),
      isNot(const AppRoute.tracking(NavigationFixtures.workshop)),
    );
    await navigation.open(const AppRoute.tracking(NavigationFixtures.roadside));
    expect(navigation.current.route.record, NavigationFixtures.roadside);
    navigation.back();
    await navigation.open(const AppRoute.tracking(NavigationFixtures.workshop));
    expect(navigation.current.route.record, NavigationFixtures.workshop);
  });

  test(
    'signed-out notification resumes and rechecks access before opening',
    () async {
      expect(
        await navigation.openNotification(NavigationFixtures.otherAccount),
        NavigationOutcome.signInRequired,
      );
      expect(navigation.current.route.record, isNull);
      expect(
        await navigation.completeSignIn(NavigationFixtures.accountOne),
        NavigationOutcome.recovery,
      );
      expect(navigation.current.route, const AppRoute.recovery());
      expect(navigation.current.route.record, isNull);
      expect(navigation.entries, hasLength(2));
      navigation.back();
      expect(navigation.current.route, const AppRoute.home());
    },
  );

  test('invalid, expired, missing and unauthorized records use identical safe recovery', () async {
    navigation.replaceSession(NavigationFixtures.accountOne);
    for (final invoke in [
      () => navigation.openNotification(null),
      () => navigation.openNotification(
        NavigationFixtures.roadside,
        expired: true,
      ),
      () => navigation.openNotification(NavigationFixtures.missing),
      () => navigation.openNotification(NavigationFixtures.otherAccount),
      () => navigation.openNotification((
        id: ' ',
        fulfilment: FulfilmentContext.roadsideBattery,
      )),
    ]) {
      expect(await invoke(), NavigationOutcome.recovery);
      expect(navigation.current.route, const AppRoute.recovery());
      expect(navigation.current.route.record, isNull);
      expect(navigation.current.route.draft, isNull);
      navigation.back();
      expect(navigation.current.route, const AppRoute.home());
    }
  });

  test(
    'Garage entries share the same contract and return to the specific source',
    () async {
      navigation.replaceSession(NavigationFixtures.accountOne);
      await navigation.open(
        const AppRoute.garage(),
        returnFocus: 'home-garage',
      );
      final route = navigation.current.route;
      navigation.back();
      expect(navigation.restoration?.focusKey, 'home-garage');
      await navigation.open(const AppRoute.account());
      final account = navigation.current.id;
      await navigation.open(
        const AppRoute.garage(),
        returnFocus: 'account-garage',
      );
      expect(navigation.current.route, route);
      navigation.back();
      expect(navigation.current.id, account);
      expect(navigation.restoration?.focusKey, 'account-garage');
    },
  );

  test(
    'session replacement clears private stack, vehicle and active booking',
    () async {
      navigation.replaceSession(NavigationFixtures.accountOne);
      navigation.updateHomeContext((
        category: HomeCategory.essential,
        vehicleId: 'account-a-vehicle',
        activeBooking: NavigationFixtures.roadside,
      ));
      await navigation.open(const AppRoute.account());
      await navigation.open(const AppRoute.ordersAndBookings());
      await navigation.open(
        const AppRoute.tracking(NavigationFixtures.roadside),
      );
      navigation.replaceSession(NavigationFixtures.accountTwo);
      expect(navigation.entries, hasLength(1));
      expect(navigation.current.route, const AppRoute.home());
      expect(navigation.homeContext.category, HomeCategory.essential);
      expect(navigation.homeContext.vehicleId, isNull);
      expect(navigation.homeContext.activeBooking, isNull);
      expect(
        await navigation.openNotification(NavigationFixtures.roadside),
        NavigationOutcome.recovery,
      );
      expect(navigation.current.route.record, isNull);
    },
  );

  test('the resolver never opens records before authorization', () async {
    final reply = Completer<RecordAccess>();
    final controller = AppNavigationController(
      accessPolicy: (_) => RouteAccess.signInRequired,
      resolveRecord: (_, _) => reply.future,
      initialAccountId: NavigationFixtures.accountOne,
    );
    addTearDown(controller.dispose);
    final opening = controller.openNotification(NavigationFixtures.roadside);
    expect(controller.isResolving, isTrue);
    expect(controller.current.route, const AppRoute.home());
    expect(
      await controller.openNotification(NavigationFixtures.roadside),
      NavigationOutcome.ignored,
    );
    reply.complete(RecordAccess.authorized);
    expect(await opening, NavigationOutcome.opened);
    expect(controller.current.route.record, NavigationFixtures.roadside);
  });

  test(
    'late record replies cannot reopen another session or a cancelled lookup',
    () async {
      final replies = <Completer<RecordAccess>>[];
      final controller = AppNavigationController(
        accessPolicy: (_) => RouteAccess.signInRequired,
        resolveRecord: (_, _) {
          final reply = Completer<RecordAccess>();
          replies.add(reply);
          return reply.future;
        },
        initialAccountId: NavigationFixtures.accountOne,
      );
      addTearDown(controller.dispose);
      final oldSession = controller.openNotification(
        NavigationFixtures.roadside,
      );
      controller.replaceSession(NavigationFixtures.accountTwo);
      final newSession = controller.openNotification(
        NavigationFixtures.otherAccount,
      );
      replies[0].complete(RecordAccess.authorized);
      expect(await oldSession, NavigationOutcome.ignored);
      expect(controller.current.route, const AppRoute.home());
      expect(controller.back(), isTrue);
      replies[1].complete(RecordAccess.authorized);
      expect(await newSession, NavigationOutcome.ignored);
      expect(controller.current.route, const AppRoute.home());
      expect(controller.isResolving, isFalse);
    },
  );

  test(
    'a newer lookup supersedes an older request in the same session',
    () async {
      final replies = <Completer<RecordAccess>>[];
      final controller = AppNavigationController(
        accessPolicy: (_) => RouteAccess.signInRequired,
        resolveRecord: (_, _) {
          final reply = Completer<RecordAccess>();
          replies.add(reply);
          return reply.future;
        },
        initialAccountId: NavigationFixtures.accountOne,
      );
      addTearDown(controller.dispose);
      final older = controller.openNotification(NavigationFixtures.roadside);
      final newer = controller.openNotification(NavigationFixtures.workshop);
      replies[1].complete(RecordAccess.authorized);
      expect(await newer, NavigationOutcome.opened);
      replies[0].complete(RecordAccess.authorized);
      expect(await older, NavigationOutcome.ignored);
      expect(controller.current.route.record, NavigationFixtures.workshop);
      expect(controller.entries, hasLength(2));
    },
  );

  test(
    'lookup failure and unavailable destination expose only recovery',
    () async {
      final controller = AppNavigationController(
        accessPolicy: (route) => route.destination == AppDestination.garage
            ? RouteAccess.unavailable
            : RouteAccess.signInRequired,
        resolveRecord: (_, _) async =>
            throw StateError('private fixture error'),
        initialAccountId: NavigationFixtures.accountOne,
      );
      addTearDown(controller.dispose);
      expect(
        await controller.open(const AppRoute.garage()),
        NavigationOutcome.recovery,
      );
      controller.back();
      expect(
        await controller.openNotification(NavigationFixtures.roadside),
        NavigationOutcome.recovery,
      );
      expect(controller.current.route, const AppRoute.recovery());
    },
  );

  test(
    'malformed fixture messages and unknown contexts cannot choose a route',
    () async {
      navigation.replaceSession(NavigationFixtures.accountOne);
      for (final message in [
        'invalid fixture data',
        ('demo-record-01', 'unknown', false),
        ('demo-record-01', 'roadsideBattery'),
        ('demo-record-01', 'roadsideBattery', true),
      ]) {
        expect(
          await NavigationFixtures.openNotification(navigation, message),
          NavigationOutcome.recovery,
        );
        expect(navigation.current.route, const AppRoute.recovery());
        navigation.back();
      }
      expect(
        await NavigationFixtures.openNotification(navigation, (
          'demo-record-01',
          'workshopBooking',
          false,
        )),
        NavigationOutcome.opened,
      );
      expect(navigation.current.route.record, NavigationFixtures.workshop);
    },
  );

  test(
    'blank session identifiers do not enable protected destinations',
    () async {
      navigation.replaceSession(' ');
      expect(navigation.accountId, isNull);
      expect(
        await navigation.open(const AppRoute.account()),
        NavigationOutcome.signInRequired,
      );
    },
  );

  test(
    'a native pop cancels pending lookup and ignores an old page callback',
    () async {
      final reply = Completer<RecordAccess>();
      final controller = AppNavigationController(
        accessPolicy: (_) => RouteAccess.signInRequired,
        resolveRecord: (_, _) => reply.future,
        initialAccountId: NavigationFixtures.accountOne,
      );
      addTearDown(controller.dispose);
      await controller.open(const AppRoute.account(), returnFocus: 'account');
      final removed = controller.current.id;
      final pending = controller.openNotification(NavigationFixtures.roadside);
      controller.pageRemoved(removed);
      expect(controller.current.route, const AppRoute.home());
      expect(controller.restoration?.focusKey, 'account');
      reply.complete(RecordAccess.authorized);
      expect(await pending, NavigationOutcome.ignored);
      await controller.open(const AppRoute.garage());
      controller.pageRemoved(removed);
      expect(controller.current.route, const AppRoute.garage());
    },
  );
  test('primary root selection replaces tab history while shortcut Back restores origin', () async {
    navigation.replaceSession(NavigationFixtures.accountOne);
    final root = navigation.entries.first.id;
    await navigation.selectPrimary(const AppRoute.account());
    final account = navigation.current;
    expect(account, navigation.primaryEntry);
    await navigation.selectPrimary(
      const AppRoute.garage(),
      preserveOrigin: true,
    );
    expect(navigation.current.route, const AppRoute.garage());
    expect(navigation.back(), isTrue);
    expect(navigation.current.id, account.id);
    await navigation.selectPrimary(const AppRoute.marketplace());
    expect(navigation.entries, hasLength(2));
    expect(navigation.entries.first.id, root);
    expect(navigation.primaryEntry.route, const AppRoute.marketplace());
    await navigation.open(
      const AppRoute.batteryPurchase((draftId: 'draft', vehicleId: 'vehicle')),
    );
    expect(navigation.primaryEntry.route, const AppRoute.marketplace());
    expect(navigation.current.isPrimarySelection, isFalse);
    expect(navigation.back(), isTrue);
    expect(navigation.current.route, const AppRoute.marketplace());
    await navigation.selectPrimary(const AppRoute.home());
    expect(navigation.entries, hasLength(1));
  });

  test('protected primary selection resumes only through confirmed sign-in and resets with session', () async {
    expect(
      await navigation.selectPrimary(const AppRoute.garage()),
      NavigationOutcome.signInRequired,
    );
    expect(navigation.primaryEntry.route, const AppRoute.home());
    expect(navigation.pendingDestination, const AppRoute.garage());
    expect(navigation.back(), isTrue);
    expect(navigation.pendingDestination, isNull);
    expect(
      await navigation.selectPrimary(const AppRoute.garage()),
      NavigationOutcome.signInRequired,
    );
    await navigation.completeSignIn(NavigationFixtures.accountOne);
    expect(navigation.primaryEntry.route, const AppRoute.garage());
    expect(navigation.current.isPrimarySelection, isTrue);
    expect(navigation.pendingDestination, isNull);
    expect(
      await navigation.selectPrimary(
        const AppRoute.garage(vehicleId: 'private'),
      ),
      NavigationOutcome.ignored,
    );
    navigation.replaceSession(null);
    expect(navigation.primaryEntry.route, const AppRoute.home());
    expect(navigation.entries, hasLength(1));
  });
}
