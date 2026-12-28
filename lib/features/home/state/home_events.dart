/// Local event vocabulary from the Home handoff (294:4485). No raw fields,
/// record IDs, coordinates, telephone numbers, or credentials can be passed.
enum HomeEventKind {
  viewed,
  locationSelection,
  batterySelected,
  urgentCallSelected,
  quickServiceSelected,
  trackingOpened,
  addVehicleSelected,
  reminderOpened,
  branchOpened,
  partnerDestinationOpened,
  sectionLoad,
}

enum HomeEventOutcome { entry, failure, success, recovery }

enum HomeDataSection { vehicles, bookings, notifications }

typedef HomeEvent = ({
  HomeEventKind kind,
  HomeEventOutcome outcome,
  HomeDataSection? section,
});

class HomeEvents {
  const HomeEvents([this._record]);
  final void Function(HomeEvent)? _record;

  void record(
    HomeEventKind kind,
    HomeEventOutcome outcome, [
    HomeDataSection? section,
  ]) {
    try {
      _record?.call((kind: kind, outcome: outcome, section: section));
    } on Object {
      // An optional local diagnostic observer must never affect navigation.
    }
  }
}
