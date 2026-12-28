enum DemoWorkshop {
  petalingJaya('Petaling Jaya'),
  klCentral('KL Central');

  const DemoWorkshop(this.label);

  final String label;
}

enum DemoAppointmentDay {
  friday('Fri', '27', 'Friday, 27 November 2026'),
  saturday('Sat', '28', 'Saturday, 28 November 2026');

  const DemoAppointmentDay(this.weekday, this.date, this.fullDate);

  final String weekday;
  final String date;
  final String fullDate;
}

typedef DemoSlotKey = ({DemoWorkshop workshop, String slotId});
typedef DemoAvailabilityRequest = ({
  int sequence,
  DemoWorkshop workshop,
  DemoAppointmentDay day,
});

enum DemoSlotStatus { available, unavailable, disabled }

class DemoTimeSlot {
  const DemoTimeSlot(this.key, this.label, this.status);

  final DemoSlotKey key;
  final String label;
  final DemoSlotStatus status;
}

/// Deterministic requests and responses for Gallery QA. Each refresh carries
/// its sequence and context so an outdated response cannot update another view.
class BookingControlsFixture {
  final _responses = <(DemoWorkshop, DemoAppointmentDay), List<DemoTimeSlot>>{};
  final _selections = <(DemoWorkshop, DemoAppointmentDay), DemoSlotKey>{};
  DemoWorkshop _workshop = DemoWorkshop.petalingJaya;
  DemoAppointmentDay _day = DemoAppointmentDay.friday;
  DemoAvailabilityRequest? _pending;
  bool _needsReplacement = false;
  int _sequence = 0;

  (DemoWorkshop, DemoAppointmentDay) get _context => (_workshop, _day);
  DemoWorkshop get workshop => _workshop;
  DemoAppointmentDay get day => _day;
  DemoSlotKey? get selection => _selections[_context];
  bool get needsReplacement => _needsReplacement;
  bool get isRefreshing => _pending != null;
  List<DemoTimeSlot> get slots =>
      _responses[_context] ?? _snapshot(_workshop, _day);

  void selectWorkshop(DemoWorkshop workshop) {
    if (workshop == _workshop) return;
    _workshop = workshop;
    _resetRefresh();
  }

  void selectDay(DemoAppointmentDay day) {
    if (day == _day) return;
    _day = day;
    _resetRefresh();
  }

  void _resetRefresh() {
    _pending = null;
    _needsReplacement = false;
  }

  void selectSlot(DemoSlotKey key) {
    if (isRefreshing || !_isAvailable(key)) return;
    _selections[_context] = key;
    _needsReplacement = false;
  }

  DemoAvailabilityRequest startRefresh() {
    final request = (sequence: ++_sequence, workshop: _workshop, day: _day);
    _pending = request;
    return request;
  }

  /// Applying this fixture's first Friday refresh at Petaling Jaya takes the
  /// 11:00 slot. KL Central keeps its separate 11:00 slot available.
  bool deliverRefresh(DemoAvailabilityRequest request) {
    if (request != _pending) return false;
    final context = (request.workshop, request.day);
    _responses[context] = _snapshot(context.$1, context.$2, refreshed: true);
    _pending = null;
    if (selection case final selected? when !_isAvailable(selected)) {
      _selections.remove(context);
      _needsReplacement = true;
    }
    return true;
  }

  bool _isAvailable(DemoSlotKey key) => slots.any(
    (slot) => slot.key == key && slot.status == DemoSlotStatus.available,
  );

  static List<DemoTimeSlot> _snapshot(
    DemoWorkshop workshop,
    DemoAppointmentDay day, {
    bool refreshed = false,
  }) {
    final slotTaken =
        refreshed &&
        workshop == DemoWorkshop.petalingJaya &&
        day == DemoAppointmentDay.friday;
    DemoTimeSlot slot(String id, String label, DemoSlotStatus status) =>
        DemoTimeSlot(
          (workshop: workshop, slotId: '${day.name}-$id'),
          label,
          status,
        );
    return List.unmodifiable([
      slot('early', '09:00', DemoSlotStatus.available),
      slot(
        'morning',
        '11:00',
        slotTaken ? DemoSlotStatus.unavailable : DemoSlotStatus.available,
      ),
      slot('afternoon', '14:00', DemoSlotStatus.unavailable),
      slot('late', '16:00', DemoSlotStatus.disabled),
    ]);
  }
}
