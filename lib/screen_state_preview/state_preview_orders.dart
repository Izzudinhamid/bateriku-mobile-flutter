import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app/state/confirmed_session.dart';
import '../app/state/screen_data.dart';
import '../design_system/tokens/bateriku_tokens.dart';
import '../design_system/widgets/bateriku_button.dart';
import '../design_system/widgets/bateriku_cards.dart';
import '../design_system/widgets/bateriku_feedback.dart';
import 'state_preview_fixtures.dart';
import 'state_preview_widgets.dart';

class StatePreviewOrders extends StatefulWidget {
  const StatePreviewOrders({super.key, required this.session});
  final ConfirmedSession session;

  @override
  State<StatePreviewOrders> createState() => _StatePreviewOrdersState();
}

class _StatePreviewOrdersState extends State<StatePreviewOrders> {
  final _service =
      ManualFixtureService<String, ReadOutcome<List<FixtureOrder>>>();
  late final _orders = ScreenDataController<String, List<FixtureOrder>>(
    loader: _service.request,
    session: widget.session,
    retainOnError: true,
    allowOfflineRetention: true,
  );
  final _public = ScreenDataController<String, String>(
    loader: (_, _) async => const ReadValue('Public services remain usable.'),
  );
  late final _customer = ScreenDataController<String, FixtureCustomer>(
    loader: (_, account) async => ReadValue(StateFixtures.customer(account!)),
    session: widget.session,
  );
  bool _inspected = false;

  @override
  void initState() {
    super.initState();
    _orders.addListener(_changed);
    _public.addListener(_changed);
    _customer.addListener(_changed);
    unawaited(_public.load('public-services'));
  }

  void _changed() {
    if (_orders.state.currentData == null) _inspected = false;
    if (mounted) setState(() {});
  }

  void _start() => unawaited(_orders.load('orders'));

  void _deliver(
    ReadOutcome<List<FixtureOrder>> Function(
      FixtureCall<String, ReadOutcome<List<FixtureOrder>>>,
    )
    outcome, {
    bool oldest = false,
  }) {
    if (_service.pending.isEmpty) _start();
    final pending = _service.pending;
    if (pending.isEmpty) return;
    final call = oldest ? pending.first : pending.last;
    call.complete(outcome(call));
    setState(() {});
  }

  void _success({bool oldest = false, bool updated = false}) => _deliver(
    (call) =>
        ReadValue(StateFixtures.orders(call.accountId!, updated: updated)),
    oldest: oldest,
  );

  @override
  void dispose() {
    _orders.removeListener(_changed);
    _public.removeListener(_changed);
    _customer.removeListener(_changed);
    _orders.dispose();
    _public.dispose();
    _customer.dispose();
    _service.finishPending(const ReadFailed(ReadFailure.error));
    super.dispose();
  }

  Widget _control(String label, VoidCallback? onPressed) => BaterikuButton(
    label: label,
    variant: ButtonVariant.secondary,
    onPressed: onPressed,
  );

  @override
  Widget build(BuildContext context) {
    final state = _orders.state;
    final account = widget.session.accountId;
    final canDeliver = account != null || _service.pending.isNotEmpty;
    return ListView(
      padding: const EdgeInsets.all(BaterikuSpace.space16),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: BaterikuSpace.space12,
          children: [
            Text(
              'Data and recovery',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            PreviewSessionControls(session: widget.session),
            if (_public.state.currentData case final public?)
              BaterikuNotice(
                kind: BaterikuNoticeKind.info,
                title: 'Independent public section',
                message: public,
              ),
            if (_customer.state.currentData case final customer?)
              BaterikuNotice(
                kind: BaterikuNoticeKind.info,
                title: customer.label,
                message: customer.kind == FixtureCustomerKind.returning
                    ? 'Returning customer fixture'
                    : 'New customer fixture',
              ),
            _control(
              'Load customer fixture',
              account == null
                  ? null
                  : () => unawaited(_customer.load('customer')),
            ),
            Text(
              'Orders fixture',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            PreviewReadFeedback(state: state, onRetry: _start),
            if (state.data case final orders?)
              for (final order in orders)
                if (state.isRetained)
                  BaterikuSummaryRow(
                    label: order.record.id,
                    amount: order.amountLabel,
                  )
                else
                  BaterikuOrderCard(
                    category: 'Roadside fixture',
                    reference: order.record.id,
                    status: order.status == FixtureOrderStatus.completed
                        ? BaterikuStatusKind.success
                        : BaterikuStatusKind.warning,
                    statusLabel: order.status == FixtureOrderStatus.completed
                        ? 'Completed'
                        : 'In progress',
                    item: order.item,
                    amount: order.amountLabel,
                    onOpen: () => setState(() => _inspected = true),
                  ),
            if (_inspected) const Text('Confirmed fixture order selected.'),
            Text('Pending fixture responses: ${_service.pending.length}'),
            _control('Start / refresh orders', _start),
            _control('Complete success', canDeliver ? () => _success() : null),
            _control(
              'Complete empty',
              canDeliver ? () => _deliver((_) => const ReadEmpty()) : null,
            ),
            for (final (label, failure) in [
              ('Complete error', ReadFailure.error),
              ('Go offline', ReadFailure.offline),
              ('Unavailable data', ReadFailure.unavailable),
              ('Deny access', ReadFailure.unauthorized),
              ('Unknown response', ReadFailure.unknown),
            ])
              _control(
                label,
                canDeliver ? () => _deliver((_) => ReadFailed(failure)) : null,
              ),
            Text(
              'Late responses',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const Text(
              'Start two requests. Complete the newer response, then deliver the older one. You can also switch accounts before completing a pending response.',
            ),
            _control(
              'Start two requests',
              account == null
                  ? null
                  : () {
                      _start();
                      _start();
                    },
            ),
            _control(
              'Complete newest (updated)',
              _service.pending.length >= 2
                  ? () => _success(updated: true)
                  : null,
            ),
            _control(
              'Deliver oldest response',
              _service.pending.isNotEmpty ? () => _success(oldest: true) : null,
            ),
            _control('Reset orders', _orders.reset),
          ],
        ),
      ],
    );
  }
}
