import 'dart:async';

import '../app/navigation/app_route.dart';
import '../app/state/progress_timeline.dart';

/// Explicitly controlled, local test double. Completing a request from the
/// preview makes its order deterministic without delays or network access.
class FixtureCall<K extends Object, R extends Object> {
  FixtureCall(this.key, this.accountId);

  final K key;
  final String? accountId;
  final _completion = Completer<R>();

  Future<R> get future => _completion.future;
  bool get isCompleted => _completion.isCompleted;
  void complete(R result) => _completion.complete(result);
}

class ManualFixtureService<K extends Object, R extends Object> {
  final _calls = <FixtureCall<K, R>>[];

  List<FixtureCall<K, R>> get pending =>
      _calls.where((call) => !call.isCompleted).toList();

  Future<R> request(K key, String? accountId) {
    final call = FixtureCall<K, R>(key, accountId);
    _calls.add(call);
    return call.future.whenComplete(() {
      _calls.remove(call);
    });
  }

  void finishPending(R outcome) {
    for (final call in pending) {
      call.complete(outcome);
    }
  }
}

enum FixtureOrderStatus { inProgress, completed }

enum FixtureCustomerKind { newCustomer, returning }

typedef FixtureCustomer = ({String label, FixtureCustomerKind kind});

typedef FixtureOrder = ({
  RecordReference record,
  String item,
  String amountLabel,
  FixtureOrderStatus status,
});

enum FixtureEligibility { eligible, ineligible }

typedef FixtureSlot = ({String id, String timeLabel, bool available});

typedef FixtureOffer = ({
  String amountLabel,
  FixtureEligibility eligibility,
  String serviceDate,
  FixtureSlot slot,
});

/// All values below are synthetic examples and the display roles are local
/// QA models. No values are inferred from an API or a Figma sample price.
abstract final class StateFixtures {
  static const accountA = 'demo-account-a';
  static const accountB = 'demo-account-b';

  static FixtureCustomer customer(String accountId) => accountId == accountA
      ? (label: 'Customer A fixture', kind: FixtureCustomerKind.returning)
      : (label: 'Customer B fixture', kind: FixtureCustomerKind.newCustomer);

  static List<FixtureOrder> orders(String accountId, {bool updated = false}) =>
      List.unmodifiable([
        (
          record: (
            id: accountId == accountA ? 'demo-order-a' : 'demo-order-b',
            fulfilment: FulfilmentContext.roadsideBattery,
          ),
          item: 'Synthetic battery service',
          amountLabel: 'MYR 120.00',
          status: updated
              ? FixtureOrderStatus.completed
              : FixtureOrderStatus.inProgress,
        ),
      ]);

  static FixtureOffer offer({
    FixtureOffer? previous,
    bool? updated,
    bool? available,
    bool? eligible,
  }) => (
    amountLabel: updated == true
        ? 'MYR 135.00'
        : previous?.amountLabel ?? 'MYR 120.00',
    eligibility: eligible == null
        ? previous?.eligibility ?? FixtureEligibility.eligible
        : eligible
        ? FixtureEligibility.eligible
        : FixtureEligibility.ineligible,
    serviceDate: '19 Dec 2026 · MYT (UTC+08:00)',
    slot: (
      id: 'demo-slot-01',
      timeLabel: '10:00 AM',
      available: available ?? previous?.slot.available ?? true,
    ),
  );

  static const roadside = (
    id: 'demo-tracking-01',
    fulfilment: FulfilmentContext.roadsideBattery,
  );
  static const workshop = (
    id: 'demo-tracking-01',
    fulfilment: FulfilmentContext.workshopBooking,
  );

  static const milestones = [
    'Order confirmed',
    'Assigned',
    'On the way',
    'Completed',
  ];

  static ProgressEvent<({String label, int index, String time})> event(
    RecordReference record,
    int index,
  ) => (
    record: record,
    eventId: 'demo-event-$index',
    version: index + 1,
    value: (
      label: milestones[index],
      index: index,
      time: '19 Dec 2026 · 09:${index}0 MYT',
    ),
  );
}
