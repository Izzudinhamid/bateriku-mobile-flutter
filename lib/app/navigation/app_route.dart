/// Application destination names. These are internal Dart contracts, not
/// production link paths or backend field names.
enum AppDestination {
  home,
  signIn,
  batteryPurchase,
  receipt,
  account,
  rewards,
  ordersAndBookings,
  notifications,
  tracking,
  marketplace,
  garage,
  addVehicle,
  recovery,
}

enum HomeCategory { roadside, carServices, essential }

/// Product fulfilment concepts from the backlog. The owning services still
/// need to agree the canonical transport representation of these values.
enum FulfilmentContext {
  roadsideBattery,
  workshopBooking,
  marketplaceInstallation,
  marketplaceShipment,
}

/// The ID and fulfilment context together identify the intended record.
typedef RecordReference = ({String id, FulfilmentContext fulfilment});

typedef BookingDraftContext = ({String? draftId, String? vehicleId});

typedef HomeNavigationContext = ({
  HomeCategory category,
  String? vehicleId,
  RecordReference? activeBooking,
});

/// Named constructors prevent callers from pairing an unrelated argument
/// bundle with a destination. Source/focus context belongs to the navigation
/// entry, so equivalent entry points use the same destination contract.
class AppRoute {
  const AppRoute._(this.destination, {this.record, this.draft, this.vehicleId});

  const AppRoute.home() : this._(AppDestination.home);
  const AppRoute.signIn() : this._(AppDestination.signIn);
  const AppRoute.batteryPurchase(BookingDraftContext draft)
    : this._(AppDestination.batteryPurchase, draft: draft);
  const AppRoute.receipt(RecordReference record)
    : this._(AppDestination.receipt, record: record);
  const AppRoute.account() : this._(AppDestination.account);
  const AppRoute.rewards() : this._(AppDestination.rewards);
  const AppRoute.ordersAndBookings() : this._(AppDestination.ordersAndBookings);
  const AppRoute.notifications() : this._(AppDestination.notifications);
  const AppRoute.tracking(RecordReference record)
    : this._(AppDestination.tracking, record: record);
  const AppRoute.marketplace() : this._(AppDestination.marketplace);
  const AppRoute.garage({String? vehicleId})
    : this._(AppDestination.garage, vehicleId: vehicleId);
  const AppRoute.addVehicle() : this._(AppDestination.addVehicle);
  const AppRoute.recovery() : this._(AppDestination.recovery);

  final AppDestination destination;
  final RecordReference? record;
  final BookingDraftContext? draft;
  final String? vehicleId;

  /// The four root destinations share a stationary navigation shell.
  /// Exact-vehicle Garage routes remain hierarchical.
  bool get isPrimaryDestination => switch (destination) {
    AppDestination.home ||
    AppDestination.marketplace ||
    AppDestination.account => true,
    AppDestination.garage => vehicleId == null,
    _ => false,
  };

  bool get hasValidArguments {
    if (vehicleId?.trim().isEmpty == true) return false;
    if (record case final reference?) {
      if (reference.id.trim().isEmpty) return false;
    }
    if (draft case final context?) {
      if (context.draftId?.trim().isEmpty == true ||
          context.vehicleId?.trim().isEmpty == true) {
        return false;
      }
    }
    return true;
  }

  @override
  bool operator ==(Object other) =>
      other is AppRoute &&
      destination == other.destination &&
      record == other.record &&
      draft == other.draft &&
      vehicleId == other.vehicleId;

  @override
  int get hashCode => Object.hash(destination, record, draft, vehicleId);
}
