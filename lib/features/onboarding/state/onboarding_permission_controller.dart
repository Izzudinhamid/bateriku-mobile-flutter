import 'package:flutter/foundation.dart';

import '../../../app/state/confirmed_session.dart';

enum OnboardingPermissionKind { location, notifications }

enum OnboardingPermissionStatus {
  undetermined,
  granted,
  denied,
  restricted,
  unavailable,
}

/// Normalized platform result. The adapter owns request and Settings
/// eligibility, and must supply the observed status.
typedef OnboardingPermissionAccess = ({
  OnboardingPermissionStatus status,
  bool canRequest,
  bool canOpenSettings,
});

enum OnboardingLocationAvailability { available, unavailable }

typedef OnboardingLocationStatus = ({
  OnboardingPermissionAccess access,
  OnboardingLocationAvailability? availability,
});

typedef OnboardingManualLocation = ({String id, String title, String detail});

typedef OnboardingLocationOutcome = ({
  OnboardingLocationStatus location,
  OnboardingManualLocation? manualLocation,
});

/// Completes after leaving Settings. Merely launching Settings implies no
/// permission change. The manual result requests the existing chooser.
enum OnboardingSettingsExit { returned, chooseManually, unavailable }

typedef OnboardingPermissionReader =
    Future<OnboardingPermissionAccess> Function(OnboardingPermissionKind kind);

/// Session-scoped permission coordination. Inject platform adapters or
/// deterministic test doubles. No Auth operation or location data belongs here.
class OnboardingPermissionController extends ChangeNotifier {
  OnboardingPermissionController({
    required this.session,
    required this._read,
    required this._request,
    required this._lookup,
  }) {
    session.addListener(_sessionChanged);
  }

  final ConfirmedSession session;
  final OnboardingPermissionReader _read;
  final OnboardingPermissionReader _request;
  final Future<OnboardingLocationAvailability> Function() _lookup;

  static const unavailable = (
    status: OnboardingPermissionStatus.unavailable,
    canRequest: false,
    canOpenSettings: false,
  );

  OnboardingLocationStatus? _location;
  OnboardingPermissionAccess? _notifications;
  bool _busy = false;
  bool _disposed = false;
  int _generation = 0;

  OnboardingLocationStatus? get location => _location;
  OnboardingPermissionAccess? get notifications => _notifications;
  bool get isBusy => _busy;
  bool get locationAvailable =>
      location?.access.status == OnboardingPermissionStatus.granted &&
      location?.availability == OnboardingLocationAvailability.available;
  bool get notificationAuthorized =>
      notifications?.status == OnboardingPermissionStatus.granted;

  bool _current(int generation) => !_disposed && _generation == generation;

  int? _begin() {
    if (_busy || _disposed) return null;
    final generation = ++_generation;
    _busy = true;
    notifyListeners();
    return generation;
  }

  void _finish(int generation) {
    if (!_current(generation)) return;
    _busy = false;
    notifyListeners();
  }

  /// Call only for an explicit contextual action. Read first so already
  /// granted, restricted and permanently denied permissions are not requested.
  Future<bool> resolve(OnboardingPermissionKind kind) async {
    final generation = _begin();
    if (generation == null) return false;
    try {
      return await _observe(kind, generation, requestIfNeeded: true);
    } finally {
      _finish(generation);
    }
  }

  /// The supplied adapter completes after the user returns or cannot open
  /// Settings. The subsequent read, rather than the handoff, establishes state.
  Future<OnboardingSettingsExit?> recoverLocation(
    Future<OnboardingSettingsExit> Function() openSettings,
  ) async {
    if (location?.access.canOpenSettings != true) return null;
    final generation = _begin();
    if (generation == null) return null;
    try {
      OnboardingSettingsExit result;
      try {
        result = await openSettings();
      } on Exception {
        result = OnboardingSettingsExit.unavailable;
      }
      if (!_current(generation)) return null;
      if (result != OnboardingSettingsExit.unavailable) {
        if (!await _observe(
          OnboardingPermissionKind.location,
          generation,
          requestIfNeeded: false,
        )) {
          return null;
        }
      }
      return result;
    } finally {
      _finish(generation);
    }
  }

  Future<bool> _observe(
    OnboardingPermissionKind kind,
    int generation, {
    required bool requestIfNeeded,
  }) async {
    OnboardingPermissionAccess access;
    try {
      access = await _read(kind);
      if (!_current(generation)) return false;
      if (requestIfNeeded &&
          access.canRequest &&
          (access.status == OnboardingPermissionStatus.undetermined ||
              access.status == OnboardingPermissionStatus.denied)) {
        access = await _request(kind);
      }
    } on Exception {
      access = unavailable;
    }
    if (!_current(generation)) return false;
    if (kind == OnboardingPermissionKind.notifications) {
      _notifications = access;
      return true;
    }
    OnboardingLocationAvailability? availability;
    if (access.status == OnboardingPermissionStatus.granted) {
      try {
        availability = await _lookup();
      } on Exception {
        availability = OnboardingLocationAvailability.unavailable;
      }
    }
    if (!_current(generation)) return false;
    _location = (access: access, availability: availability);
    return true;
  }

  /// Route cancellation invalidates pending results while preserving already
  /// acknowledged status. Account changes also clear the prior observations.
  void cancel({bool notify = true}) {
    if (_disposed) return;
    _generation++;
    _busy = false;
    if (notify) notifyListeners();
  }

  void _sessionChanged() {
    _location = null;
    _notifications = null;
    cancel();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    session.removeListener(_sessionChanged);
    super.dispose();
  }
}
