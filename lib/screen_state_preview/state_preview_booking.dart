import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app/navigation/app_route.dart';
import '../app/state/confirmed_session.dart';
import '../app/state/screen_data.dart';
import '../app/state/submission_state.dart';
import '../design_system/tokens/bateriku_tokens.dart';
import '../design_system/widgets/bateriku_booking_controls.dart';
import '../design_system/widgets/bateriku_button.dart';
import '../design_system/widgets/bateriku_cards.dart';
import '../design_system/widgets/bateriku_feedback.dart';
import '../design_system/widgets/bateriku_feedback_state.dart';
import '../design_system/widgets/bateriku_text_field.dart';
import 'state_preview_fixtures.dart';
import 'state_preview_widgets.dart';

class StatePreviewBooking extends StatefulWidget {
  const StatePreviewBooking({super.key, required this.session});
  final ConfirmedSession session;

  @override
  State<StatePreviewBooking> createState() => _StatePreviewBookingState();
}

class _StatePreviewBookingState extends State<StatePreviewBooking> {
  final _note = TextEditingController();
  String? _selectedSlot;
  ReadOutcome<FixtureOffer> _nextOffer = ReadValue(StateFixtures.offer());
  final _service =
      ManualFixtureService<String, SubmissionOutcome<RecordReference>>();
  late final _offer = ScreenDataController<String, FixtureOffer>(
    loader: (_, _) async => _nextOffer,
    session: widget.session,
  );
  late final _submission = SubmissionController<String, RecordReference>(
    session: widget.session,
    submit: _service.request,
    reconcile: _service.request,
  );

  @override
  void initState() {
    super.initState();
    _offer.addListener(_offerChanged);
    _submission.addListener(_changed);
    widget.session.addListener(_sessionChanged);
  }

  void _sessionChanged() {
    _note.clear();
    _selectedSlot = null;
    _changed();
  }

  void _offerChanged() {
    final offer = _offer.state.currentData;
    if (_offer.state.phase == ReadPhase.unauthorized ||
        (offer != null &&
            (!offer.slot.available || offer.slot.id != _selectedSlot))) {
      _selectedSlot = null;
    }
    _changed();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _showOffer(ReadOutcome<FixtureOffer> outcome) {
    _nextOffer = outcome;
    unawaited(_offer.load('demo-offer'));
  }

  bool get _validSelection {
    final offer = _offer.state.currentData;
    return offer != null &&
        offer.eligibility == FixtureEligibility.eligible &&
        offer.slot.available &&
        offer.slot.id == _selectedSlot;
  }

  void _submit() {
    if (!_validSelection) return;
    // The fixture owner supplies this stable reference. The shared controller
    // reuses it for reconciliation and only a verified retry can submit again.
    final account = widget.session.accountId;
    if (account != null) unawaited(_submission.submit('demo-attempt-$account'));
  }

  void _deliver(
    SubmissionOutcome<RecordReference> Function(
      FixtureCall<String, SubmissionOutcome<RecordReference>>,
    )
    result,
  ) {
    final call = _service.pending.lastOrNull;
    if (call == null) return;
    call.complete(result(call));
    _changed();
  }

  @override
  void dispose() {
    widget.session.removeListener(_sessionChanged);
    _offer.removeListener(_offerChanged);
    _submission.removeListener(_changed);
    _offer.dispose();
    _submission.dispose();
    _service.finishPending(const SubmissionUncertain());
    _note.dispose();
    super.dispose();
  }

  Widget _control(String label, VoidCallback? action) => BaterikuButton(
    label: label,
    variant: ButtonVariant.secondary,
    onPressed: action,
  );

  @override
  Widget build(BuildContext context) {
    final offerState = _offer.state;
    final submission = _submission.state;
    final pending = _service.pending.isNotEmpty;
    final signedIn = widget.session.accountId != null;
    final (title, message, kind) = switch (submission.phase) {
      SubmissionPhase.initial => (
        'Ready',
        'Select an eligible available fixture slot.',
        BaterikuNoticeKind.info,
      ),
      SubmissionPhase.submitting => (
        'Submitting',
        'Waiting for the owning fixture service.',
        BaterikuNoticeKind.info,
      ),
      SubmissionPhase.uncertain => (
        'Uncertain result',
        'Check the original attempt before another submission.',
        BaterikuNoticeKind.warning,
      ),
      SubmissionPhase.reconciling => (
        'Checking previous submission',
        'Waiting for authoritative reconciliation.',
        BaterikuNoticeKind.info,
      ),
      SubmissionPhase.retryAllowed => (
        'Retry permitted',
        'The fixture service confirmed another attempt is allowed.',
        BaterikuNoticeKind.warning,
      ),
      SubmissionPhase.confirmed => (
        'Confirmed',
        'The fixture service returned a booking reference.',
        BaterikuNoticeKind.success,
      ),
      SubmissionPhase.unauthorized => (
        'Access unavailable',
        'The current session cannot view this result.',
        BaterikuNoticeKind.error,
      ),
    };
    return ListView(
      padding: const EdgeInsets.all(BaterikuSpace.space16),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: BaterikuSpace.space12,
          children: [
            Text(
              'Booking and submission',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            PreviewSessionControls(session: widget.session),
            const Text(
              'Synthetic prices and appointments are supplied by the fixture service.',
            ),
            BaterikuTextField(
              label: 'Demo note (optional)',
              controller: _note,
              placeholder: 'Example note',
              enabled: signedIn,
            ),
            PreviewReadFeedback(
              state: offerState,
              onRetry: signedIn
                  ? () => _showOffer(ReadValue(StateFixtures.offer()))
                  : null,
            ),
            if (offerState.data case final offer?) ...[
              BaterikuSummaryRow(
                label: 'Fixture quote',
                amount: offer.amountLabel,
                kind: BaterikuSummaryKind.total,
              ),
              BaterikuStatusBadge(
                kind: offer.eligibility == FixtureEligibility.eligible
                    ? BaterikuStatusKind.success
                    : BaterikuStatusKind.warning,
                label: offer.eligibility == FixtureEligibility.eligible
                    ? 'Eligible'
                    : 'Ineligible',
              ),
              Text(offer.serviceDate),
              Align(
                alignment: Alignment.centerLeft,
                child: TimeSlot(
                  label: offer.slot.timeLabel,
                  selected:
                      _selectedSlot == offer.slot.id && offer.slot.available,
                  availability: !offer.slot.available
                      ? BookingAvailability.unavailable
                      : offerState.currentData == null
                      ? BookingAvailability.disabled
                      : BookingAvailability.available,
                  onSelected:
                      offer.slot.available && offerState.currentData != null
                      ? () => setState(() => _selectedSlot = offer.slot.id)
                      : null,
                ),
              ),
              if (!offer.slot.available)
                const BaterikuNotice(
                  kind: BaterikuNoticeKind.warning,
                  title: 'Slot unavailable',
                  message: 'Refresh and select an available slot. Your note is retained.',
                ),
            ],
            _control(
              'Load eligible offer',
              signedIn
                  ? () => _showOffer(ReadValue(StateFixtures.offer()))
                  : null,
            ),
            _control(
              'Refresh quote',
              signedIn
                  ? () => _showOffer(
                      ReadValue(
                        StateFixtures.offer(
                          previous: offerState.data,
                          updated: true,
                        ),
                      ),
                    )
                  : null,
            ),
            _control(
              'Expire selected slot',
              signedIn
                  ? () => _showOffer(
                      ReadValue(
                        StateFixtures.offer(
                          previous: offerState.data,
                          available: false,
                        ),
                      ),
                    )
                  : null,
            ),
            _control(
              'Ineligible offer',
              signedIn
                  ? () => _showOffer(
                      ReadValue(
                        StateFixtures.offer(
                          previous: offerState.data,
                          eligible: false,
                        ),
                      ),
                    )
                  : null,
            ),
            _control(
              'Unknown offer response',
              signedIn
                  ? () => _showOffer(const ReadFailed(ReadFailure.unknown))
                  : null,
            ),
            Text(
              'Transaction fixture',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (submission.phase == SubmissionPhase.confirmed)
              BaterikuFeedbackState(
                variant: BaterikuFeedbackVariant.success,
                title: title,
                message: '$message ${submission.confirmedData!.id}',
                liveRegion: true,
              )
            else
              BaterikuNotice(
                kind: kind,
                title: title,
                message: message,
                liveRegion: true,
              ),
            BaterikuButton(
              label: 'Submit booking',
              onPressed: _validSelection && _submission.canSubmit
                  ? _submit
                  : null,
              isLoading: submission.phase == SubmissionPhase.submitting,
              loadingLabel: 'Submitting…',
            ),
            BaterikuButton(
              label: 'Check previous submission',
              variant: ButtonVariant.secondary,
              onPressed: _submission.canReconcile
                  ? () => unawaited(_submission.reconcile())
                  : null,
              isLoading: submission.phase == SubmissionPhase.reconciling,
              loadingLabel: 'Checking…',
            ),
            Text('Pending transaction responses: ${_service.pending.length}'),
            _control(
              'Return uncertain result',
              pending
                  ? () => _deliver((_) => const SubmissionUncertain())
                  : null,
            ),
            _control(
              'Return confirmed booking',
              pending
                  ? () => _deliver(
                      (call) => SubmissionConfirmed((
                        id: call.accountId == StateFixtures.accountA
                            ? 'demo-booking-a'
                            : 'demo-booking-b',
                        fulfilment: FulfilmentContext.roadsideBattery,
                      )),
                    )
                  : null,
            ),
            _control(
              'Return retry permitted',
              pending
                  ? () => _deliver((_) => const SubmissionRetryAllowed())
                  : null,
            ),
            _control(
              'Deny transaction access',
              pending ? () => _deliver((_) => const SubmissionDenied()) : null,
            ),
          ],
        ),
      ],
    );
  }
}
