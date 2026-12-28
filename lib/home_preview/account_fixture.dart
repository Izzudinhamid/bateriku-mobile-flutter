import '../app/navigation/app_navigation_controller.dart';
import '../app/navigation/app_route.dart';
import '../app/state/screen_data.dart';
import '../features/account/state/account_controller.dart';
import '../onboarding_preview/onboarding_otp_preview.dart';
import '../onboarding_preview/onboarding_profile_fixture.dart';
import 'home_fixture.dart';

enum AccountPreviewScenario {
  standard,
  loading,
  empty,
  partial,
  error,
  offline,
  offlineCached,
  mixed,
  unauthorized,
  unavailable;

  static AccountPreviewScenario parse(String name) =>
      values.where((value) => value.name == name).firstOrNull ?? standard;
}

/// In-memory development adapter. Source identity is represented by the
/// existing route reference, with fixture-only IDs and fulfilment contexts.
class AccountFixture {
  AccountFixture(this.home, this.scenario, {this.additionalRecords});

  final HomeFixture home;
  final AccountPreviewScenario scenario;
  final List<AccountHistoryRecord> Function(String? account)? additionalRecords;
  final _summaryReads = <String, int>{};
  final _historyReads = <String, int>{};

  static const roadside = AccountHistoryRecord(
    reference: (
      id: 'RSA-BP-20481',
      fulfilment: FulfilmentContext.roadsideBattery,
    ),
    title: 'Delkor 46B24L 45Ah',
    displayReference: 'BAT-20481',
    kind: 'Roadside Battery Purchase',
    status: 'Order placed',
    updatedLabel: '04 Nov 2026, 10:33 AM (+08:00)',
    statusMessage: 'We’ve received your order.',
  );
  static const installation = AccountHistoryRecord(
    reference: (
      id: 'BTK-I-10293',
      fulfilment: FulfilmentContext.marketplaceInstallation,
    ),
    title: 'Battery installation',
    displayReference: 'BTK-I-10293',
    kind: 'Marketplace installation',
    status: 'Installation scheduled',
  );
  static const workshop = AccountHistoryRecord(
    reference: (
      id: 'fixture-periodical-01',
      fulfilment: FulfilmentContext.workshopBooking,
    ),
    title: 'Periodical Service',
    displayReference: 'CS-PS-20421',
    kind: 'Workshop booking',
    status: 'Request received',
  );
  // Additional identity case is exclusive to the mixed fixture scenario.
  static const shipment = AccountHistoryRecord(
    reference: (
      id: 'BTK-I-10293',
      fulfilment: FulfilmentContext.marketplaceShipment,
    ),
    title: 'Battery installation',
    displayReference: 'BTK-I-10293',
    kind: 'Marketplace shipment',
    status: 'Order placed',
  );

  List<AccountHistoryRecord> records(String? account) {
    if (!home.isKnownAccount(account)) return const [];
    final returning = account == OnboardingOtpFixture.accountId;
    final homeRecords = home.records(account);
    return distinctHistory([
      // Always prioritize the current acknowledged Home record when a
      // displayed order has the same identity in both fixture sources.
      for (final booking in homeRecords)
        AccountHistoryRecord(
          reference: booking.reference,
          title: booking.reference == roadside.reference
              ? roadside.title
              : booking.title,
          displayReference: booking.reference == roadside.reference
              ? roadside.displayReference
              : booking.reference.id,
          kind:
              booking.reference.fulfilment == FulfilmentContext.roadsideBattery
              ? roadside.kind
              : 'Workshop booking',
          status: booking.status,
        ),
      ...?additionalRecords?.call(account),
      if (returning && scenario != AccountPreviewScenario.empty) ...[
        roadside,
        installation,
        workshop,
        if (scenario == AccountPreviewScenario.mixed) shipment,
      ],
    ]);
  }

  AccountHistoryRecord? findRecord(
    RecordReference reference,
    String? account,
  ) =>
      records(account)
          .where((record) => record.reference == reference)
          .firstOrNull;

  Future<RecordAccess> resolveRecord(
    RecordReference reference,
    String? account,
  ) async {
    if (!home.isKnownAccount(account) ||
        scenario == AccountPreviewScenario.unauthorized) {
      return RecordAccess.unauthorized;
    }
    return findRecord(reference, account) == null
        ? RecordAccess.missing
        : RecordAccess.authorized;
  }

  Future<ReadOutcome<AccountSummary>> loadSummary(
    String _,
    String? account,
  ) async {
    if (!home.isKnownAccount(account)) {
      return const ReadFailed(ReadFailure.unauthorized);
    }
    final count = _summaryReads.update(
      account!,
      (n) => n + 1,
      ifAbsent: () => 1,
    );
    if (scenario == AccountPreviewScenario.loading && count == 1) {
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    if (scenario == AccountPreviewScenario.partial && count == 1) {
      return const ReadFailed(ReadFailure.error);
    }
    final isNew = account == OnboardingProfileFixture.accountId;
    return ReadValue((newCustomer: isNew, points: isNew ? 0 : 350));
  }

  Future<ReadOutcome<List<AccountHistoryRecord>>> loadHistory(
    String _,
    String? account,
  ) async {
    if (!home.isKnownAccount(account)) {
      return const ReadFailed(ReadFailure.unauthorized);
    }
    final count = _historyReads.update(
      account!,
      (n) => n + 1,
      ifAbsent: () => 1,
    );
    if (scenario == AccountPreviewScenario.loading && count == 1) {
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    if (scenario == AccountPreviewScenario.unauthorized && count > 1) {
      return const ReadFailed(ReadFailure.unauthorized);
    }
    if (scenario == AccountPreviewScenario.error && count == 1) {
      return const ReadFailed(ReadFailure.error);
    }
    if (scenario == AccountPreviewScenario.offline && count == 1 ||
        scenario == AccountPreviewScenario.offlineCached && count == 2) {
      return const ReadFailed(ReadFailure.offline);
    }
    final value = records(account);
    return value.isEmpty ? const ReadEmpty() : ReadValue(value);
  }

  void clearReadCounts() {
    _summaryReads.clear();
    _historyReads.clear();
  }
}
