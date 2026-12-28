import '../app/navigation/app_route.dart';
import '../app/state/screen_data.dart';
import '../app/state/submission_state.dart';
import '../design_system/assets/bateriku_assets.dart';
import '../features/garage/state/garage_controller.dart';
import '../features/account/state/account_controller.dart';
import '../features/home/state/home_dashboard_controller.dart';
import '../onboarding_preview/onboarding_otp_preview.dart';
import '../onboarding_preview/onboarding_profile_fixture.dart';
import 'home_fixture.dart';

enum GaragePreviewScenario {
  standard,
  source,
  loading,
  error,
  offline,
  offlineCached,
  catalogueUnavailable,
  saveFailure,
  uncertain,
  removalFailure,
  reminderFailure,
  historyError,
  warrantyActive,
  warrantyExpired,
  warrantyUnavailable,
  unavailableService;

  static GaragePreviewScenario parse(String name) =>
      values.where((value) => value.name == name).firstOrNull ?? standard;
}

/// Deterministic account-scoped simulated provider. No production catalogue,
/// plate, ownership, persistence, reminder or warranty contract is implied.
class GarageFixture implements GarageRepository {
  GarageFixture(this.homeScenario, this.scenario);

  final HomePreviewScenario homeScenario;
  final GaragePreviewScenario scenario;
  List<HomeBooking> Function(String? account)? bookingHistory;

  static const catalogue = GarageCatalogue(
    {
      'Honda': ['City'],
      'Perodua': ['Myvi'],
      'Proton': ['S70', 'eMas 5 Mk1'],
    },
    {
      'City': ['2026'],
      'Myvi': ['2026'],
      'S70': ['2026'],
      'eMas 5 Mk1': ['2026'],
    },
    {
      'S70': ['SS11'],
      'eMas 5 Mk1': ['Standard'],
    },
    {
      'City': ['Petrol'],
      'Myvi': ['Petrol'],
      'S70': ['Petrol'],
      'eMas 5 Mk1': ['EV'],
    },
    [
      'Grey',
      'White',
      'Silver',
      'Black',
      'Red',
      'Blue',
      'Brown',
      'Green',
      'Pink',
      'Yellow',
      'Gold',
      'Orange',
      'Purple',
      'Beige',
      'Maroon',
      'Custom',
    ],
  );

  static const honda = GarageVehicle(
    id: 'fixture-honda',
    primary: true,
    draft: (
      plate: 'VKE 4821',
      make: 'Honda',
      model: 'City',
      year: '2026',
      variant: null,
      fuel: 'Petrol',
      colour: null,
      mileage: null,
    ),
  );
  static const myvi = GarageVehicle(
    id: 'fixture-myvi',
    draft: (
      plate: 'ABC 1234',
      make: 'Perodua',
      model: 'Myvi',
      year: '2026',
      variant: null,
      fuel: 'Petrol',
      colour: null,
      mileage: null,
    ),
  );
  static const proton = GarageVehicle(
    id: 'fixture-proton-s70',
    primary: true,
    photo: BaterikuAssets.garageS70Photo,
    hero: BaterikuAssets.garageS70Hero,
    draft: (
      plate: 'ABS12345',
      make: 'Proton',
      model: 'S70',
      year: '2026',
      variant: 'SS11',
      fuel: 'Petrol',
      colour: 'Blue',
      mileage: null,
    ),
  );
  static const ev = GarageVehicle(
    id: 'fixture-proton-emas',
    photo: BaterikuAssets.garageEmasPhoto,
    draft: (
      plate: 'ABC1234521',
      make: 'Proton',
      model: 'eMas 5 Mk1',
      year: '2026',
      variant: 'Standard',
      fuel: 'EV',
      colour: 'White',
      mileage: 120000,
    ),
  );

  final _saved = <String, List<GarageVehicle>>{};
  final _removed = <String, Set<String>>{};
  final _confirmed = <(String, int), GarageWriteResult>{};
  final _reads = <String, int>{};
  final _historyReads = <String, int>{};
  int _catalogueReads = 0;
  int _nextVehicle = 0;
  bool _failedSave = false,
      _failedRemove = false,
      _failedReminder = false,
      _uncertainSave = false;

  bool known(String? account) =>
      account == OnboardingOtpFixture.accountId ||
      account == OnboardingProfileFixture.accountId;

  List<GarageVehicle> _vehicles(String account) => _saved.putIfAbsent(
    account,
    () => account == OnboardingProfileFixture.accountId
        ? []
        : scenario == GaragePreviewScenario.source
        ? [proton, ev]
        : homeScenario == HomePreviewScenario.multiple
        ? [honda, myvi]
        : [honda],
  );

  List<GarageVehicle> records(String? account) =>
      known(account) ? List.unmodifiable(_vehicles(account!)) : const [];

  GarageVehicle? record(String id, String? account) =>
      records(account).where((v) => v.id == id).firstOrNull;

  HomeVehicles homeVehicles(String account) {
    final vehicles = records(account);
    return (
      vehicles: [
        for (final v in vehicles)
          HomeVehicle(
            id: v.id,
            title: '${v.modelName} · ${v.draft.plate}',
            reminder: v.reminders.isNotEmpty || v.id == honda.id
                ? 'Maintenance reminder'
                : null,
          ),
      ],
      defaultId: vehicles.where((v) => v.primary).firstOrNull?.id,
    );
  }

  @override
  String normalizePlate(String value) =>
      value.replaceAll(RegExp(r'\s+'), '').toUpperCase();

  @override
  String? plateError(String value) =>
      value.trim().isEmpty ||
          RegExp(r'^[A-Z]+[0-9]+$').hasMatch(normalizePlate(value))
      ? null
      : 'Enter a valid plate number, for example VKE 4821.';

  @override
  DateTime get fixtureToday => DateTime(2026, 11, 23);

  @override
  Future<ReadOutcome<List<GarageVehicle>>> readVehicles(
    String key,
    String? account,
  ) async {
    if (!known(account)) return const ReadFailed(ReadFailure.unauthorized);
    final count = _reads.update(account!, (n) => n + 1, ifAbsent: () => 1);
    if (scenario == GaragePreviewScenario.loading && count == 1) {
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    if (scenario == GaragePreviewScenario.error && count == 1) {
      return const ReadFailed(ReadFailure.error);
    }
    if (scenario == GaragePreviewScenario.offline && count == 1 ||
        scenario == GaragePreviewScenario.offlineCached && count == 2) {
      return const ReadFailed(ReadFailure.offline);
    }
    final rows = records(account);
    return rows.isEmpty ? const ReadEmpty() : ReadValue(rows);
  }

  @override
  Future<ReadOutcome<GarageCatalogue>> readCatalogue(
    String key,
    String? account,
  ) async {
    if (scenario == GaragePreviewScenario.catalogueUnavailable &&
        ++_catalogueReads == 1) {
      return const ReadFailed(ReadFailure.unavailable);
    }
    return const ReadValue(catalogue);
  }

  static const sourceHistory = (
    reference: (
      id: 'fixture-garage-periodical-completed',
      fulfilment: FulfilmentContext.workshopBooking,
    ),
    title: 'Periodical Service',
    detail: 'Service date  12 Nov 2026\nWorkshop  BGarage Kuala Lumpur\nSchedule  10:00 AM',
    status: 'Completed',
  );

  List<AccountHistoryRecord> additionalHistory(String? account) => [
    if (scenario == GaragePreviewScenario.source &&
        account == OnboardingOtpFixture.accountId)
      AccountHistoryRecord(
        reference: sourceHistory.reference,
        title: sourceHistory.title,
        displayReference: sourceHistory.reference.id,
        kind: 'Workshop booking',
        status: sourceHistory.status,
        statusMessage: sourceHistory.detail,
      ),
  ];

  @override
  Future<ReadOutcome<List<GarageHistoryItem>>> readHistory(
    String vehicleId,
    String? account,
  ) async {
    if (!known(account) ||
        (record(vehicleId, account) == null &&
            _removed[account]?.contains(vehicleId) != true)) {
      return const ReadFailed(ReadFailure.unauthorized);
    }
    final key = '$account/$vehicleId';
    final count = _historyReads.update(key, (n) => n + 1, ifAbsent: () => 1);
    if (scenario == GaragePreviewScenario.historyError && count == 1) {
      return const ReadFailed(ReadFailure.error);
    }
    final result = <GarageHistoryItem>[
      for (final booking
          in bookingHistory?.call(account) ?? const <HomeBooking>[])
        if (booking.vehicleId == vehicleId)
          (
            reference: booking.reference,
            title: booking.title,
            detail: booking.location,
            status: booking.status,
          ),
      if (scenario == GaragePreviewScenario.source &&
          account == OnboardingOtpFixture.accountId &&
          vehicleId == proton.id)
        sourceHistory,
    ];
    return result.isEmpty
        ? const ReadEmpty()
        : ReadValue(List.unmodifiable(result));
  }

  @override
  Future<SubmissionOutcome<GarageWriteResult>> submit(
    GarageAttempt attempt,
    String account,
  ) async {
    if (!known(account)) return const SubmissionDenied();
    final key = (account, attempt.id);
    if (_confirmed[key] case final result?) return SubmissionConfirmed(result);
    if (attempt.change is SaveGarageVehicle &&
        scenario == GaragePreviewScenario.saveFailure &&
        !_failedSave) {
      _failedSave = true;
      return const SubmissionRetryAllowed();
    }
    if (attempt.change is RemoveGarageVehicle &&
        scenario == GaragePreviewScenario.removalFailure &&
        !_failedRemove) {
      _failedRemove = true;
      return const SubmissionRetryAllowed();
    }
    if (attempt.change is SaveGarageReminder &&
        scenario == GaragePreviewScenario.reminderFailure &&
        !_failedReminder) {
      _failedReminder = true;
      return const SubmissionRetryAllowed();
    }
    final result = _apply(attempt.change, account);
    if (result == null) return const SubmissionDenied();
    _confirmed[key] = result;
    if (attempt.change is SaveGarageVehicle &&
        scenario == GaragePreviewScenario.uncertain &&
        !_uncertainSave) {
      _uncertainSave = true;
      return const SubmissionUncertain();
    }
    return SubmissionConfirmed(result);
  }

  GarageWriteResult? _apply(GarageChange change, String account) {
    final vehicles = _vehicles(account);
    switch (change) {
      case SaveGarageVehicle(:final draft, :final vehicleId):
        if (draft.plate.trim().isEmpty ||
            plateError(draft.plate) != null ||
            !catalogue.supports(draft)) {
          return null;
        }
        final duplicate = vehicles
            .where(
              (v) =>
                  v.id != vehicleId &&
                  normalizePlate(v.draft.plate) == normalizePlate(draft.plate),
            )
            .firstOrNull;
        if (duplicate != null) return GarageDuplicate(duplicate.id);
        if (vehicleId != null) {
          final index = vehicles.indexWhere((v) => v.id == vehicleId);
          if (index < 0) return null;
          final previous = vehicles[index];
          // A changed model must never keep misleading source photography.
          final updated =
              previous.draft.make == draft.make &&
                  previous.draft.model == draft.model
              ? previous.updated(draft: draft)
              : GarageVehicle(
                  id: previous.id,
                  draft: draft,
                  primary: previous.primary,
                  reminders: previous.reminders,
                );
          vehicles[index] = updated;
          return GarageSaved(updated);
        }
        final created = GarageVehicle(
          id: 'fixture-vehicle-${++_nextVehicle}',
          draft: draft,
          primary: vehicles.isEmpty,
        );
        vehicles.add(created);
        return GarageSaved(created);
      case RemoveGarageVehicle(:final vehicleId):
        final index = vehicles.indexWhere((v) => v.id == vehicleId);
        if (index < 0) return null;
        final removed = vehicles.removeAt(index);
        _removed.putIfAbsent(account, () => {}).add(vehicleId);
        if (removed.primary && vehicles.isNotEmpty) {
          vehicles[0] = vehicles[0].updated(primary: true);
        }
        return GarageRemoved(vehicleId);
      case SaveGarageReminder(:final vehicleId, :final reminder):
        final index = vehicles.indexWhere((v) => v.id == vehicleId);
        if (index < 0 || reminder.date == null && reminder.mileage == null) {
          return null;
        }
        final updated = vehicles[index].updated(
          reminders: {...vehicles[index].reminders, reminder.kind: reminder},
        );
        vehicles[index] = updated;
        return GarageSaved(updated);
    }
  }

  @override
  Future<SubmissionOutcome<GarageWriteResult>> reconcile(
    GarageAttempt attempt,
    String account,
  ) async {
    if (!known(account)) return const SubmissionDenied();
    final result = _confirmed[(account, attempt.id)];
    return result == null
        ? const SubmissionRetryAllowed()
        : SubmissionConfirmed(result);
  }

  @override
  Future<ReadOutcome<GarageWarrantyOutcome>> readWarranty(
    String vehicleId,
    String? account,
  ) async {
    if (record(vehicleId, account) == null) {
      return const ReadFailed(ReadFailure.unauthorized);
    }
    return ReadValue(switch (scenario) {
      GaragePreviewScenario.warrantyActive => GarageWarrantyOutcome.active,
      GaragePreviewScenario.warrantyExpired => GarageWarrantyOutcome.expired,
      GaragePreviewScenario.warrantyUnavailable =>
        GarageWarrantyOutcome.unavailable,
      GaragePreviewScenario.source when vehicleId == proton.id =>
        GarageWarrantyOutcome.active,
      _ => GarageWarrantyOutcome.noRecord,
    });
  }
}
