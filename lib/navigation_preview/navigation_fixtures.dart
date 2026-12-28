import '../app/navigation/app_navigation_controller.dart';
import '../app/navigation/app_route.dart';

/// All identifiers, access assignments and notification outcomes in this file
/// are deterministic QA data. The production owner supplies those contracts.
abstract final class NavigationFixtures {
  static const accountOne = 'demo-account-a';
  static const accountTwo = 'demo-account-b';

  static const roadside = (
    id: 'demo-record-01',
    fulfilment: FulfilmentContext.roadsideBattery,
  );
  static const workshop = (
    id: 'demo-record-01',
    fulfilment: FulfilmentContext.workshopBooking,
  );
  static const otherAccount = (
    id: 'demo-record-02',
    fulfilment: FulfilmentContext.roadsideBattery,
  );
  static const missing = (
    id: 'demo-missing',
    fulfilment: FulfilmentContext.roadsideBattery,
  );

  static const _owners = <RecordReference, String>{
    roadside: accountOne,
    workshop: accountOne,
    otherAccount: accountTwo,
  };

  static AppNavigationController createController() => AppNavigationController(
    accessPolicy: accessPolicy,
    resolveRecord: resolveRecord,
  );

  /// Only fixture protection rules. The real guest and protected-entry
  /// decisions remain open under D02.
  static RouteAccess accessPolicy(AppRoute route) =>
      switch (route.destination) {
        AppDestination.home ||
        AppDestination.marketplace ||
        AppDestination.signIn ||
        AppDestination.recovery => RouteAccess.public,
        _ => RouteAccess.signInRequired,
      };

  static Future<RecordAccess> resolveRecord(
    RecordReference reference,
    String? accountId,
  ) async {
    final owner = _owners[reference];
    if (owner == null) return RecordAccess.missing;
    return owner == accountId
        ? RecordAccess.authorized
        : RecordAccess.unauthorized;
  }

  /// The QA notification source sends a local tuple, with no production URI
  /// or payload schema. Invalid shapes and unknown context values fail into
  /// the same route recovery as a malformed external entry.
  static Future<NavigationOutcome> openNotification(
    AppNavigationController navigation,
    Object? fixtureMessage, {
    String? returnFocus,
  }) {
    if (fixtureMessage case (
      final String id,
      final String context,
      final bool expired,
    )) {
      final fulfilment = FulfilmentContext.values
          .where((value) => value.name == context)
          .firstOrNull;
      if (fulfilment != null) {
        return navigation.openNotification(
          (id: id, fulfilment: fulfilment),
          expired: expired,
          returnFocus: returnFocus,
        );
      }
    }
    return navigation.openNotification(null, returnFocus: returnFocus);
  }
}
