import '../navigation/app_route.dart';

/// The adapter supplies an authoritative comparable order/version and stable
/// event identity. These internal fields do not specify server payloads.
typedef ProgressEvent<T extends Object> = ({
  RecordReference record,
  String eventId,
  int version,
  T value,
});

enum ProgressUpdate { applied, historical, repeated, differentRecord, conflict }

/// Immutable, fulfilment-scoped timeline. Ambiguous versions or conflicting
/// duplicates require owner refresh and never advance the visible status.
class ProgressTimeline<T extends Object> {
  ProgressTimeline(this.record) : events = const [];
  ProgressTimeline._(this.record, this.events);

  final RecordReference record;
  final List<ProgressEvent<T>> events;

  ProgressEvent<T>? get current => events.lastOrNull;

  ({ProgressTimeline<T> timeline, ProgressUpdate outcome}) merge(
    ProgressEvent<T> event,
  ) {
    if (event.record != record) {
      return (timeline: this, outcome: ProgressUpdate.differentRecord);
    }
    if (record.id.trim().isEmpty || event.eventId.trim().isEmpty) {
      return (timeline: this, outcome: ProgressUpdate.conflict);
    }
    for (final existing in events) {
      if (existing.eventId == event.eventId) {
        return (
          timeline: this,
          outcome: existing == event
              ? ProgressUpdate.repeated
              : ProgressUpdate.conflict,
        );
      }
      if (existing.version == event.version) {
        return (timeline: this, outcome: ProgressUpdate.conflict);
      }
    }
    final ordered = [...events, event]
      ..sort((a, b) => a.version.compareTo(b.version));
    final updated = ProgressTimeline<T>._(record, List.unmodifiable(ordered));
    return (
      timeline: updated,
      outcome: updated.current == event
          ? ProgressUpdate.applied
          : ProgressUpdate.historical,
    );
  }
}
