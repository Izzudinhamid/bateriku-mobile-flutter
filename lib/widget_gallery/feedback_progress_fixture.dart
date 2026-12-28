/// Deterministic tracking events for the Gallery only. The sequence represents
/// authoritative ordering and is independent of when a reply arrives.
typedef DemoProgressEvent = ({
  String orderId,
  String eventId,
  int sequence,
  int milestone,
  String time,
});

const demoProgressEvents = <DemoProgressEvent>[
  (
    orderId: 'demo-001',
    eventId: 'accepted',
    sequence: 10,
    milestone: 0,
    time: '09:00',
  ),
  (
    orderId: 'demo-001',
    eventId: 'assigned',
    sequence: 20,
    milestone: 1,
    time: '09:10',
  ),
  (
    orderId: 'demo-001',
    eventId: 'en-route',
    sequence: 30,
    milestone: 2,
    time: '09:20',
  ),
  (
    orderId: 'demo-001',
    eventId: 'complete',
    sequence: 40,
    milestone: 3,
    time: '09:40',
  ),
];

enum DemoEventResult { applied, historical, repeated, differentOrder }

class DemoTrackingFeed {
  DemoTrackingFeed({required this.orderId});

  final String orderId;
  final _events = <String, DemoProgressEvent>{};
  DemoProgressEvent? _current;

  DemoProgressEvent? get current => _current;

  List<DemoProgressEvent> get events =>
      _events.values.toList()..sort((a, b) => a.sequence.compareTo(b.sequence));

  DemoEventResult record(DemoProgressEvent event) {
    if (event.orderId != orderId) return DemoEventResult.differentOrder;
    if (_events.containsKey(event.eventId)) return DemoEventResult.repeated;
    _events[event.eventId] = event;
    if (_current case final current? when current.sequence >= event.sequence) {
      return DemoEventResult.historical;
    }
    _current = event;
    return DemoEventResult.applied;
  }
}
