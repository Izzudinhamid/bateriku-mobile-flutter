import 'package:material_ui/material_ui.dart';

import '../app/state/confirmed_session.dart';
import '../app/state/screen_data.dart';
import '../design_system/tokens/bateriku_tokens.dart';
import '../design_system/widgets/bateriku_button.dart';
import '../design_system/widgets/bateriku_feedback.dart';
import '../design_system/widgets/bateriku_feedback_state.dart';
import 'state_preview_fixtures.dart';

class PreviewSessionControls extends StatelessWidget {
  const PreviewSessionControls({super.key, required this.session});

  final ConfirmedSession session;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: BaterikuSpace.space8,
      children: [
        Text('Demo session: ${session.accountId ?? "Guest"}'),
        Row(
          spacing: BaterikuSpace.space8,
          children: [
            Expanded(
              child: BaterikuButton(
                label: 'Account A',
                variant: ButtonVariant.secondary,
                onPressed: () => session.replace(StateFixtures.accountA),
              ),
            ),
            Expanded(
              child: BaterikuButton(
                label: 'Account B',
                variant: ButtonVariant.secondary,
                onPressed: () => session.replace(StateFixtures.accountB),
              ),
            ),
          ],
        ),
        BaterikuButton(
          label: 'Sign out',
          variant: ButtonVariant.secondary,
          onPressed: session.accountId == null
              ? null
              : () => session.replace(null),
        ),
      ],
    ),
  );
}

/// Preview composition of accepted feedback widgets. Copy is specific to the
/// internal QA scenarios and production recovery copy remains owner-defined.
class PreviewReadFeedback<T extends Object> extends StatelessWidget {
  const PreviewReadFeedback({
    super.key,
    required this.state,
    required this.onRetry,
  });

  final ScreenData<T> state;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final (title, message) = switch (state.phase) {
      ReadPhase.initial => ('Initial', 'Choose a fixture request to begin.'),
      ReadPhase.loading => ('Loading', 'Waiting for a fixture response.'),
      ReadPhase.refreshing => (
        'Refreshing',
        state.isRetained
            ? 'Retained details are read-only.'
            : 'Waiting for a fixture response.',
      ),
      ReadPhase.success => ('Success', 'Confirmed fixture data received.'),
      ReadPhase.empty => ('Empty', 'Retrieval confirmed zero records.'),
      ReadPhase.error => ('Error', 'The request failed. Retry this section.'),
      ReadPhase.offline when state.isRetained => (
        'Offline with cached data',
        'Showing retained fixture data. Refresh after reconnecting.',
      ),
      ReadPhase.offline => ('Offline without cache', 'Reconnect and retry.'),
      ReadPhase.unavailable => (
        'Unavailable',
        'The requested data is unavailable.',
      ),
      ReadPhase.unauthorized => (
        'Access unavailable',
        'Private data is hidden. Use an authorized session.',
      ),
      ReadPhase.unknown => (
        'Unknown outcome',
        'Refresh to obtain a supported result.',
      ),
    };
    if (state.phase == ReadPhase.loading || state.phase == ReadPhase.empty) {
      return BaterikuFeedbackState(
        variant: state.phase == ReadPhase.loading
            ? BaterikuFeedbackVariant.loading
            : BaterikuFeedbackVariant.emptyOrders,
        title: title,
        message: message,
        liveRegion: true,
      );
    }
    if (state.phase == ReadPhase.success) {
      return BaterikuStatusBadge(
        kind: BaterikuStatusKind.success,
        label: title,
        liveRegion: true,
      );
    }
    if (state.phase == ReadPhase.initial ||
        state.phase == ReadPhase.refreshing) {
      return BaterikuNotice(
        kind: BaterikuNoticeKind.info,
        title: title,
        message: message,
        liveRegion: true,
      );
    }
    final retry = state.phase != ReadPhase.unauthorized ? onRetry : null;
    if (state.isRetained) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: BaterikuSpace.space8,
        children: [
          BaterikuNotice(
            kind: BaterikuNoticeKind.warning,
            title: title,
            message: message,
            liveRegion: true,
          ),
          if (retry != null)
            BaterikuButton(label: 'Retry section', onPressed: retry),
        ],
      );
    }
    return BaterikuFeedbackState(
      variant: BaterikuFeedbackVariant.error,
      title: title,
      message: message,
      actionLabel: retry == null ? null : 'Retry section',
      onAction: retry,
      liveRegion: true,
    );
  }
}
