import '../features/onboarding/state/onboarding_permission_controller.dart';

enum PermissionPreviewScenario {
  locationGranted('Location permission granted'),
  locationDenied('Location permission denied'),
  locationRestricted('Restricted location access'),
  locationUnavailable('Location unavailable / lookup failure'),
  manual('Manual location selection'),
  settingsUnchanged('Settings return · unchanged'),
  settingsGranted('Settings return · granted'),
  notificationGranted('Notification permission granted'),
  notificationDenied('Notification permission denied'),
  protectedContext('Cancellation and protected intent');

  const PermissionPreviewScenario(this.label);
  final String label;
}

/// Deterministic permission service fixture. All values simulate OS reports.
/// Nothing is sent to a platform API or to a backend.
class OnboardingPermissionFixture {
  OnboardingPermissionFixture(this.scenario) {
    location = switch (scenario) {
      PermissionPreviewScenario.locationGranted ||
      PermissionPreviewScenario.locationDenied => undetermined,
      PermissionPreviewScenario.locationRestricted => restricted,
      PermissionPreviewScenario.locationUnavailable =>
        OnboardingPermissionController.unavailable,
      _ => denied,
    };
  }

  static const undetermined = (
    status: OnboardingPermissionStatus.undetermined,
    canRequest: true,
    canOpenSettings: false,
  );
  static const granted = (
    status: OnboardingPermissionStatus.granted,
    canRequest: false,
    canOpenSettings: true,
  );
  static const denied = (
    status: OnboardingPermissionStatus.denied,
    canRequest: false,
    canOpenSettings: true,
  );
  static const restricted = (
    status: OnboardingPermissionStatus.restricted,
    canRequest: false,
    canOpenSettings: false,
  );
  static const sampleLocation = (
    id: 'fixture-shah-alam',
    title: 'Shah Alam, Selangor',
    detail: 'Use for nearby services',
  );

  final PermissionPreviewScenario scenario;
  late OnboardingPermissionAccess location;
  OnboardingPermissionAccess notifications = undetermined;
  OnboardingLocationAvailability availability =
      OnboardingLocationAvailability.available;
  int locationReads = 0;
  int locationRequests = 0;
  int notificationRequests = 0;
  int settingsVisits = 0;

  Future<OnboardingPermissionAccess> read(OnboardingPermissionKind kind) async {
    if (kind == OnboardingPermissionKind.location) {
      locationReads++;
      return location;
    }
    return notifications;
  }

  Future<OnboardingPermissionAccess> request(
    OnboardingPermissionKind kind,
  ) async {
    if (kind == OnboardingPermissionKind.location) {
      locationRequests++;
      location = scenario == PermissionPreviewScenario.locationGranted
          ? granted
          : denied;
      return location;
    }
    notificationRequests++;
    notifications = scenario == PermissionPreviewScenario.notificationGranted
        ? granted
        : denied;
    return notifications;
  }

  Future<OnboardingLocationAvailability> lookup() async => availability;

  void simulateLookupFailure() {
    location = (
      status: OnboardingPermissionStatus.granted,
      canRequest: false,
      canOpenSettings: false,
    );
    availability = OnboardingLocationAvailability.unavailable;
  }

  void simulateUnavailablePermission() {
    location = OnboardingPermissionController.unavailable;
    availability = OnboardingLocationAvailability.available;
  }

  void simulateSettingsAllow() {
    if (scenario == PermissionPreviewScenario.settingsGranted) {
      location = granted;
    }
  }
}
