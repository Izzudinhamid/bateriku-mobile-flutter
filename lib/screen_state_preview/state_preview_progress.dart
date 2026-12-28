import 'package:material_ui/material_ui.dart';

import '../app/navigation/app_route.dart';
import '../app/state/confirmed_session.dart';
import '../app/state/progress_timeline.dart';
import '../design_system/tokens/bateriku_tokens.dart';
import '../design_system/widgets/bateriku_button.dart';
import '../design_system/widgets/bateriku_feedback.dart';
import '../design_system/widgets/bateriku_progress.dart';
import 'state_preview_fixtures.dart';
import 'state_preview_widgets.dart';

typedef _FixtureProgress = ({String label, int index, String time});

class StatePreviewProgress extends StatefulWidget {
  const StatePreviewProgress({super.key, required this.session});
  final ConfirmedSession session;

  @override
  State<StatePreviewProgress> createState() => _StatePreviewProgressState();
}

class _StatePreviewProgressState extends State<StatePreviewProgress> {
  var _timeline = ProgressTimeline<_FixtureProgress>(StateFixtures.roadside);
  ProgressUpdate? _lastOutcome;

  @override
  void initState() {
    super.initState();
    widget.session.addListener(_clear);
  }

  void _clear() => setState(() {
    _timeline = ProgressTimeline(StateFixtures.roadside);
    _lastOutcome = null;
  });

  void _select(RecordReference record) => setState(() {
    _timeline = ProgressTimeline(record);
    _lastOutcome = null;
  });

  void _deliver(ProgressEvent<_FixtureProgress> event) {
    if (widget.session.accountId == null) return;
    final update = _timeline.merge(event);
    setState(() {
      _timeline = update.timeline;
      _lastOutcome = update.outcome;
    });
  }

  @override
  void dispose() {
    widget.session.removeListener(_clear);
    super.dispose();
  }

  Widget _control(String label, VoidCallback action) => BaterikuButton(
    label: label,
    variant: ButtonVariant.secondary,
    onPressed: widget.session.accountId == null ? null : action,
  );

  @override
  Widget build(BuildContext context) {
    final current = _timeline.current;
    final other = _timeline.record == StateFixtures.roadside
        ? StateFixtures.workshop
        : StateFixtures.roadside;
    return ListView(
      padding: const EdgeInsets.all(BaterikuSpace.space16),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: BaterikuSpace.space12,
          children: [
            Text(
              'Progress and event order',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            PreviewSessionControls(session: widget.session),
            const Text(
              'Fixture events have explicit versions. No elapsed-time advancement.',
            ),
            if (widget.session.accountId != null) ...[
              Text(
                'Record: ${_timeline.record.id} · ${_timeline.record.fulfilment.name}',
              ),
              if (current != null) ...[
                BaterikuStatusBadge(
                  kind: BaterikuStatusKind.info,
                  label: current.value.label,
                  liveRegion: true,
                ),
                BaterikuServiceProgress(
                  milestones: StateFixtures.milestones,
                  currentIndex: current.value.index,
                  liveRegion: true,
                ),
                for (final event in _timeline.events)
                  BaterikuTimelineStep(
                    status: event == current
                        ? BaterikuTimelineStatus.current
                        : BaterikuTimelineStatus.done,
                    title: event.value.label,
                    detail: event.value.time,
                    showConnector: event != current,
                  ),
              ] else
                const BaterikuNotice(
                  kind: BaterikuNoticeKind.info,
                  title: 'Waiting for progress',
                  message: 'Deliver an authoritative fixture event.',
                ),
              if (_lastOutcome case final outcome?)
                BaterikuNotice(
                  kind: outcome == ProgressUpdate.conflict
                      ? BaterikuNoticeKind.warning
                      : BaterikuNoticeKind.info,
                  title: switch (outcome) {
                    ProgressUpdate.applied => 'New current status',
                    ProgressUpdate.historical => 'Historical event retained',
                    ProgressUpdate.repeated => 'Duplicate ignored',
                    ProgressUpdate.differentRecord =>
                      'Different record ignored',
                    ProgressUpdate.conflict =>
                      'Conflicting version: refresh required',
                  },
                  message: 'Verified events: ${_timeline.events.length}',
                  liveRegion: true,
                ),
            ],
            _control(
              'Use Roadside record',
              () => _select(StateFixtures.roadside),
            ),
            _control(
              'Use Workshop record',
              () => _select(StateFixtures.workshop),
            ),
            _control(
              'Deliver order confirmed',
              () => _deliver(StateFixtures.event(_timeline.record, 0)),
            ),
            _control(
              'Deliver on the way',
              () => _deliver(StateFixtures.event(_timeline.record, 2)),
            ),
            _control(
              'Deliver late assigned',
              () => _deliver(StateFixtures.event(_timeline.record, 1)),
            ),
            _control(
              'Repeat on the way',
              () => _deliver(StateFixtures.event(_timeline.record, 2)),
            ),
            _control(
              'Deliver different record',
              () => _deliver(StateFixtures.event(other, 3)),
            ),
            _control('Deliver conflicting version', () {
              final event = StateFixtures.event(_timeline.record, 2);
              _deliver((
                record: event.record,
                eventId: 'conflicting-event',
                version: event.version,
                value: event.value,
              ));
            }),
            _control(
              'Deliver completed',
              () => _deliver(StateFixtures.event(_timeline.record, 3)),
            ),
            _control('Reset progress', _clear),
          ],
        ),
      ],
    );
  }
}
