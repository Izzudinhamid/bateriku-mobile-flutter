import 'dart:async';

import '../app/navigation/app_navigation_controller.dart';
import '../app/navigation/app_route.dart';
import '../app/state/screen_data.dart';
import '../features/home/state/home_dashboard_controller.dart';
import '../features/home/home_discovery.dart';
import '../design_system/assets/bateriku_assets.dart';
import '../features/onboarding/state/onboarding_permission_controller.dart';
import '../onboarding_preview/onboarding_permission_fixture.dart';
import '../onboarding_preview/onboarding_otp_preview.dart';
import '../onboarding_preview/onboarding_profile_fixture.dart';

/// Development-only, deterministic dashboard cases. No API or cache policy.
enum HomePreviewScenario {
  welcome,
  guest,
  noVehicle,
  returning,
  activeBooking,
  multiple,
  loading,
  partial,
  offlineCached,
  offlineNoCache,
  expired,
  lookupFailed,
  locationGranted,
  settingsGranted,
  partners,
  branches;

  static HomePreviewScenario parse(String name) =>
      values.where((v) => v.name == name).firstOrNull ?? welcome;
}

class HomeFixture {
  HomeFixture(this.scenario, {this.garageVehicles}) {
    if (scenario == HomePreviewScenario.loading) {
      _loadingTimer = Timer(const Duration(seconds: 2), () {
        _pendingVehicles.complete(
          const ReadValue((vehicles: [vehicleA], defaultId: 'fixture-honda')),
        );
        _pendingBookings.complete(const ReadEmpty());
      });
    }
  }
  final HomePreviewScenario scenario;
  final HomeVehicles Function(String account)? garageVehicles;
  static const locations = <OnboardingManualLocation>[
    OnboardingPermissionFixture.sampleLocation,
    (
      id: 'fixture-renaissance-kl',
      title: 'Renaissance Hotel Kuala Lumpur',
      detail: 'Jalan Sultan Ismail, &, Jln Ampang, 50450 Kuala Lumpur',
    ),
    (
      id: 'fixture-renai-jelutong',
      title: 'Renai Jelutong Residences',
      detail: 'Jalan Bazar U8/100, Bukit Jelutong, 40150 Shah Alam, Selangor',
    ),
    (
      id: 'fixture-renai-gombak',
      title: 'Renai Hall Taman Gombak',
      detail: 'Jalan 7, Taman Gombak, 68100 Batu Caves, Selangor',
    ),
    (
      id: 'fixture-renai-johor',
      title: 'Renaissance Johor Bahru Hotel',
      detail: 'Jalan Permas 11, Bandar Baru Permas Jaya, 81750 Johor Bahru, Johor Darul Ta’zim',
    ),
    (
      id: 'fixture-renai-homestay',
      title: 'Renai Homestay',
      detail: '19, 30/248, Jalan Tanjung Resang 30/219, Seksyen 30, 40460 Shah Alam, Selangor',
    ),
    (
      id: 'fixture-renai-kota-bharu',
      title: 'Renai Hotel Kota Bharu',
      detail: 'Jalan Sultan Yahya Petra, Kota Sri Mutiara, 15150 Kota Bharu, Kelantan',
    ),
  ];

  // This injected outcome illustrates outside-coverage recovery only.
  // It gives no real information about coverage at the shown address.
  static bool outsideWorkshopCoverage(OnboardingManualLocation? location) =>
      location?.id == 'fixture-renai-johor';

  static const _branchPhoto = BaterikuAssets.homeGarageReference;
  List<HomeBranch> get branches => scenario == HomePreviewScenario.branches
      ? const [
          (
            id: 'fixture-branch-hq',
            name: 'BGarage HQ / TTDI Jaya',
            area: 'TTDI Jaya',
            address: 'No. 15, Jalan Saujana Indah 10, Taman Perindustrian Saujana Indah, Seksyen U2, TTDI Jaya, 40150 Shah Alam, Selangor',
            photo: _branchPhoto,
          ),
          (
            id: 'fixture-branch-ev',
            name: 'BGarage Hybrid & EV — TTDI Jaya',
            area: 'TTDI Jaya',
            address: 'No. 15, Jalan Saujana Indah 10, Seksyen U2, Taman Perindustrian Saujana Indah, 40150 Shah Alam, Selangor (specializes in hybrid/EV diagnostics and battery service)',
            photo: _branchPhoto,
          ),
          (
            id: 'fixture-branch-alam',
            name: 'BGarage Puncak Alam',
            area: 'Bandar Puncak Alam, Selangor',
            address: 'Bandar Puncak Alam, Selangor',
            photo: _branchPhoto,
          ),
          (
            id: 'fixture-branch-puchong',
            name: 'BGarage Puchong',
            area: 'Puchong, Selangor',
            address: 'Puchong, Selangor',
            photo: _branchPhoto,
          ),
        ]
      : const [];

  List<HomePartnerOffer> get partnerOffers =>
      scenario == HomePreviewScenario.partners
      ? [
          (
            partner: HomePartner.woksop,
            destination: Uri.https('example.test', '/woksop'),
          ),
          (
            partner: HomePartner.bHero,
            destination: Uri.https('example.test', '/bhero'),
          ),
        ]
      : const [];

  static const vehicleA = HomeVehicle(
    id: 'fixture-honda',
    title: 'Honda City · VKE 4821',
    reminder: 'Maintenance reminder',
  );
  static const vehicleB = HomeVehicle(
    id: 'fixture-myvi',
    title: 'Perodua Myvi · ABC 1234',
  );
  static final bookingA = HomeBooking(
    reference: (
      id: 'RSA-BP-20481',
      fulfilment: FulfilmentContext.roadsideBattery,
    ),
    title: 'Battery Replacement',
    status: 'Request received',
    vehicleId: vehicleA.id,
    location: 'Shah Alam, Selangor',
    updatedAt: DateTime.utc(2026, 12, 21),
    inProgressRoadside: true,
  );
  static final bookingB = HomeBooking(
    reference: (
      id: 'fixture-workshop-02',
      fulfilment: FulfilmentContext.workshopBooking,
    ),
    title: 'Workshop service',
    status: 'Confirmed appointment',
    vehicleId: vehicleB.id,
    location: 'Fixture workshop',
    updatedAt: DateTime.utc(2026, 12, 20),
    confirmedAppointment: DateTime.utc(2026, 12, 23),
  );
  Timer? _loadingTimer;
  final _pendingVehicles = Completer<ReadOutcome<HomeVehicles>>();
  final _pendingBookings = Completer<ReadOutcome<List<HomeBooking>>>();
  int vehicleReads = 0, bookingReads = 0, unreadReads = 0;

  String? get initialAccount => switch (scenario) {
    HomePreviewScenario.welcome || HomePreviewScenario.guest => null,
    HomePreviewScenario.noVehicle => OnboardingProfileFixture.accountId,
    _ => OnboardingOtpFixture.accountId,
  };

  bool isKnownAccount(String? account) =>
      account == OnboardingOtpFixture.accountId ||
      account == OnboardingProfileFixture.accountId;
  final _confirmedBookings = <(String, String), HomeBooking>{};

  List<HomeBooking> records(String? account) {
    if (!isKnownAccount(account)) return const [];
    return [
      for (final entry in _confirmedBookings.entries)
        if (entry.key.$1 == account) entry.value,
      if (account == OnboardingOtpFixture.accountId)
        ...switch (scenario) {
          HomePreviewScenario.activeBooking ||
          HomePreviewScenario.partial ||
          HomePreviewScenario.offlineCached => [bookingA],
          HomePreviewScenario.multiple => [bookingB, bookingA],
          _ => const <HomeBooking>[],
        },
    ];
  }

  /// Internal QA only. A deterministic acknowledgement from the simulated
  /// booking owner, scoped to an account and idempotent for this fixture.
  HomeBooking? confirmFixtureBooking(String? account, {String? vehicleId}) {
    if (!isKnownAccount(account)) return null;
    return _confirmedBookings.putIfAbsent(
      (account!, vehicleId ?? vehicleA.id),
      () => HomeBooking(
        reference: (
          id: vehicleId == null || vehicleId == vehicleA.id
              ? 'fixture-confirmed-battery-001'
              : 'fixture-confirmed-battery-$vehicleId',
          fulfilment: FulfilmentContext.roadsideBattery,
        ),
        title: 'Battery Replacement',
        status: 'Order placed',
        vehicleId: vehicleId ?? vehicleA.id,
        location: 'Fixture service location',
        updatedAt: DateTime.utc(2026, 12, 21),
        inProgressRoadside: true,
      ),
    );
  }

  Future<ReadOutcome<HomeVehicles>> loadVehicles(
    String _,
    String? account,
  ) async {
    vehicleReads++;
    if (!isKnownAccount(account)) {
      return const ReadFailed(ReadFailure.unauthorized);
    }
    if (scenario == HomePreviewScenario.loading && vehicleReads == 1) {
      return _pendingVehicles.future;
    }
    if (scenario == HomePreviewScenario.partial && vehicleReads == 1) {
      return const ReadFailed(ReadFailure.error);
    }
    if (scenario == HomePreviewScenario.offlineNoCache && vehicleReads == 1 ||
        scenario == HomePreviewScenario.offlineCached && vehicleReads == 2) {
      return const ReadFailed(ReadFailure.offline);
    }
    if (garageVehicles case final read?) {
      final result = read(account!);
      return result.vehicles.isEmpty ? const ReadEmpty() : ReadValue(result);
    }
    if (account == OnboardingProfileFixture.accountId) return const ReadEmpty();
    return ReadValue((
      vehicles: scenario == HomePreviewScenario.multiple
          ? const [vehicleA, vehicleB]
          : const [vehicleA],
      defaultId: vehicleA.id,
    ));
  }

  Future<ReadOutcome<List<HomeBooking>>> loadBookings(
    String _,
    String? account,
  ) async {
    bookingReads++;
    if (!isKnownAccount(account)) {
      return const ReadFailed(ReadFailure.unauthorized);
    }
    if (scenario == HomePreviewScenario.loading && bookingReads == 1) {
      return _pendingBookings.future;
    }
    if (scenario == HomePreviewScenario.offlineNoCache && bookingReads == 1 ||
        scenario == HomePreviewScenario.offlineCached && bookingReads == 2) {
      return const ReadFailed(ReadFailure.offline);
    }
    final list = records(account);
    return list.isEmpty ? const ReadEmpty() : ReadValue(list);
  }

  bool _notificationsRead = false;
  bool hasNotificationExamples(String? account) =>
      account == OnboardingOtpFixture.accountId &&
      (scenario == HomePreviewScenario.multiple ||
          scenario == HomePreviewScenario.partners);

  bool get notificationsRead => _notificationsRead;
  void clearNotificationRead() => _notificationsRead = false;
  void markAllNotificationsRead(String? account) {
    if (hasNotificationExamples(account)) _notificationsRead = true;
  }

  Future<ReadOutcome<bool>> loadUnread(String _, String? account) async {
    unreadReads++;
    if (!isKnownAccount(account)) {
      return const ReadFailed(ReadFailure.unauthorized);
    }
    return ReadValue(hasNotificationExamples(account) && !_notificationsRead);
  }

  Future<RecordAccess> resolveRecord(
    RecordReference record,
    String? account,
  ) async => records(account).any((b) => b.reference == record)
      ? RecordAccess.authorized
      : RecordAccess.unauthorized;

  void dispose() {
    _loadingTimer?.cancel();
    if (!_pendingVehicles.isCompleted) {
      _pendingVehicles.complete(const ReadFailed(ReadFailure.unavailable));
    }
    if (!_pendingBookings.isCompleted) {
      _pendingBookings.complete(const ReadFailed(ReadFailure.unavailable));
    }
  }
}
