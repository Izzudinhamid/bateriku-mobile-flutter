import 'dart:async';

import '../../../app/navigation/app_route.dart';
import '../../../app/state/confirmed_session.dart';
import '../../../app/state/screen_data.dart';
import '../../../app/state/submission_state.dart';

/// Local display and draft contracts. The catalogue, normalization and
/// persistence policy must be supplied by an authorized vehicle adapter.
typedef VehicleDraft = ({
  String plate,
  String make,
  String model,
  String year,
  String? variant,
  String? fuel,
  String? colour,
  int? mileage,
});

enum GarageReminderKind {
  service('Service reminder'),
  roadTax('Road tax reminder'),
  insurance('Insurance reminder');

  const GarageReminderKind(this.label);
  final String label;
}

typedef GarageReminder = ({
  GarageReminderKind kind,
  String description,
  DateTime? date,
  int? mileage,
});

class GarageVehicle {
  const GarageVehicle({
    required this.id,
    required this.draft,
    this.primary = false,
    this.photo,
    this.hero,
    this.reminders = const {},
  });

  final String id;
  final VehicleDraft draft;
  final bool primary;
  final String? photo, hero;
  final Map<GarageReminderKind, GarageReminder> reminders;

  String get modelName => '${draft.make} ${draft.model}';
  String get title => '${draft.plate} · $modelName';

  GarageVehicle updated({
    VehicleDraft? draft,
    bool? primary,
    Map<GarageReminderKind, GarageReminder>? reminders,
  }) => GarageVehicle(
    id: id,
    draft: draft ?? this.draft,
    primary: primary ?? this.primary,
    photo: photo,
    hero: hero,
    reminders: Map.unmodifiable(reminders ?? this.reminders),
  );
}

typedef GarageHistoryItem = ({
  RecordReference reference,
  String title,
  String detail,
  String status,
});

class GarageCatalogue {
  const GarageCatalogue(
    this.models,
    this.years,
    this.variants,
    this.fuels,
    this.colours,
  );

  final Map<String, List<String>> models;
  final Map<String, List<String>> years;
  final Map<String, List<String>> variants;
  final Map<String, List<String>> fuels;
  final List<String> colours;

  bool supports(VehicleDraft draft) =>
      models[draft.make]?.contains(draft.model) == true &&
      years[draft.model]?.contains(draft.year) == true &&
      (draft.variant == null ||
          variants[draft.model]?.contains(draft.variant) == true) &&
      (draft.fuel == null || fuels[draft.model]?.contains(draft.fuel) == true);
}

enum GarageWarrantyOutcome { active, expired, noRecord, unavailable }

sealed class GarageChange {
  const GarageChange();
}

class SaveGarageVehicle extends GarageChange {
  const SaveGarageVehicle(this.draft, {this.vehicleId});
  final VehicleDraft draft;
  final String? vehicleId;
}

class RemoveGarageVehicle extends GarageChange {
  const RemoveGarageVehicle(this.vehicleId);
  final String vehicleId;
}

class SaveGarageReminder extends GarageChange {
  const SaveGarageReminder(this.vehicleId, this.reminder);
  final String vehicleId;
  final GarageReminder reminder;
}

typedef GarageAttempt = ({int id, GarageChange change});

sealed class GarageWriteResult {
  const GarageWriteResult();
}

class GarageSaved extends GarageWriteResult {
  const GarageSaved(this.vehicle);
  final GarageVehicle vehicle;
}

class GarageRemoved extends GarageWriteResult {
  const GarageRemoved(this.vehicleId);
  final String vehicleId;
}

class GarageDuplicate extends GarageWriteResult {
  const GarageDuplicate(this.existingId);
  final String existingId;
}

abstract interface class GarageRepository {
  Future<ReadOutcome<List<GarageVehicle>>> readVehicles(
    String key,
    String? account,
  );
  Future<ReadOutcome<GarageCatalogue>> readCatalogue(
    String key,
    String? account,
  );
  Future<ReadOutcome<List<GarageHistoryItem>>> readHistory(
    String vehicleId,
    String? account,
  );
  Future<SubmissionOutcome<GarageWriteResult>> submit(
    GarageAttempt attempt,
    String account,
  );
  Future<SubmissionOutcome<GarageWriteResult>> reconcile(
    GarageAttempt attempt,
    String account,
  );
  Future<ReadOutcome<GarageWarrantyOutcome>> readWarranty(
    String vehicleId,
    String? account,
  );
  String normalizePlate(String value);
  String? plateError(String value);
  DateTime get fixtureToday;
}

/// Local development vocabulary. No IDs, plates, free text or customer data
/// are accepted, and no analytics transport is configured.
enum GarageEvent { enteredForm, invalidInput, duplicate, retry, confirmedSave }

class GarageEvents {
  const GarageEvents([this._record]);
  final void Function(GarageEvent)? _record;
  void record(GarageEvent event) {
    try {
      _record?.call(event);
    } on Object {
      // Optional local diagnostics cannot affect vehicle management.
    }
  }
}

/// Account-scoped resources use UI-11 generations for reads and writes.
class GarageController {
  GarageController({
    required this.session,
    required this.repository,
    this.events = const GarageEvents(),
  }) : vehicles = ScreenDataController(
         session: session,
         loader: repository.readVehicles,
         retainOnError: true,
         allowOfflineRetention: true,
       ) {
    session.addListener(_sessionChanged);
  }
  final ConfirmedSession session;
  final GarageRepository repository;
  final GarageEvents events;
  final ScreenDataController<String, List<GarageVehicle>> vehicles;
  bool _opened = false;
  int _nextAttempt = 0;

  bool get isGuest => session.accountId == null;
  GarageVehicle? vehicle(String id) =>
      vehicles.state.currentData?.where((v) => v.id == id).firstOrNull;
  List<GarageVehicle> get currentVehicles =>
      vehicles.state.currentData ?? const [];

  Future<void> load() async {
    _opened = true;
    if (!isGuest) await vehicles.load('vehicles');
  }

  void _sessionChanged() {
    if (_opened && !isGuest) unawaited(load());
  }

  ScreenDataController<String, GarageCatalogue> catalogue() =>
      ScreenDataController(loader: repository.readCatalogue);
  ScreenDataController<String, List<GarageHistoryItem>> history() =>
      ScreenDataController(session: session, loader: repository.readHistory);
  ScreenDataController<String, GarageWarrantyOutcome> warranty() =>
      ScreenDataController(session: session, loader: repository.readWarranty);
  SubmissionController<GarageAttempt, GarageWriteResult> writes() =>
      SubmissionController(
        session: session,
        submit: repository.submit,
        reconcile: repository.reconcile,
      );
  GarageAttempt attempt(GarageChange change) =>
      (id: ++_nextAttempt, change: change);

  void dispose() {
    session.removeListener(_sessionChanged);
    vehicles.dispose();
  }
}
