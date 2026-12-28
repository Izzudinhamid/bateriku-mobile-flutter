import 'package:bateriku_ui/app/state/progress_timeline.dart';
import 'package:bateriku_ui/screen_state_preview/state_preview_fixtures.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'late history is sorted and repeated events do not regress progress',
    () {
      final start = ProgressTimeline<({String label, int index, String time})>(
        StateFixtures.roadside,
      );
      final newer = StateFixtures.event(StateFixtures.roadside, 2);
      final older = StateFixtures.event(StateFixtures.roadside, 1);
      final first = start.merge(newer);
      expect(first.outcome, ProgressUpdate.applied);
      final late = first.timeline.merge(older);
      expect(late.outcome, ProgressUpdate.historical);
      expect(late.timeline.events, [older, newer]);
      expect(late.timeline.current, newer);
      final repeat = late.timeline.merge(newer);
      expect(repeat.outcome, ProgressUpdate.repeated);
      expect(repeat.timeline, same(late.timeline));
      expect(() => late.timeline.events.clear(), throwsUnsupportedError);
    },
  );

  test(
    'same displayed ID with another fulfilment cannot update the record',
    () {
      final timeline =
          ProgressTimeline<({String label, int index, String time})>(
            StateFixtures.roadside,
          );
      final update = timeline.merge(
        StateFixtures.event(StateFixtures.workshop, 3),
      );
      expect(update.outcome, ProgressUpdate.differentRecord);
      expect(update.timeline.current, isNull);
    },
  );

  test(
    'duplicate ID with conflicting data and equal competing versions recover',
    () {
      final event = StateFixtures.event(StateFixtures.roadside, 2);
      final timeline =
          ProgressTimeline<({String label, int index, String time})>(
            StateFixtures.roadside,
          ).merge(event).timeline;
      final sameVersion = (
        record: event.record,
        eventId: 'other',
        version: event.version,
        value: event.value,
      );
      final changed = (
        record: event.record,
        eventId: event.eventId,
        version: event.version + 1,
        value: event.value,
      );
      for (final input in [sameVersion, changed]) {
        final result = timeline.merge(input);
        expect(result.outcome, ProgressUpdate.conflict);
        expect(result.timeline.current, event);
        expect(result.timeline.events, hasLength(1));
      }
    },
  );
}
