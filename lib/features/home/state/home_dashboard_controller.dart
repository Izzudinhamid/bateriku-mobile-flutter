import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../app/navigation/app_navigation_controller.dart';
import '../../../app/navigation/app_route.dart';
import '../../../app/state/confirmed_session.dart';
import '../../../app/state/screen_data.dart';
import '../../onboarding/state/onboarding_permission_controller.dart';
import 'home_events.dart';

@immutable
class HomeVehicle {
  const HomeVehicle({required this.id, required this.title, this.reminder});
  final String id;
  final String title;
  final String? reminder;
}

typedef HomeVehicles = ({List<HomeVehicle> vehicles, String? defaultId});

@immutable
class HomeBooking {
  const HomeBooking({
    required this.reference,
    required this.title,
    required this.status,
    required this.vehicleId,
    required this.location,
    required this.updatedAt,
    this.inProgressRoadside = false,
    this.confirmedAppointment,
  });
  final RecordReference reference;
  final String title;
  final String status;
  final String vehicleId;
  final String location;
  final DateTime updatedAt;
  final bool inProgressRoadside;
  final DateTime? confirmedAppointment;
}

/// Home reads normalized, authorized outcomes supplied by its host. It does
/// not infer provider status, account identity, cache freshness or coverage.
class HomeDashboardController extends ChangeNotifier {
  HomeDashboardController({
    required this.session,
    required this.navigation,
    required ReadLoader<String, HomeVehicles> loadVehicles,
    required ReadLoader<String, List<HomeBooking>> loadBookings,
    required ReadLoader<String, bool> loadUnread,
    this.events = const HomeEvents(),
  }) : vehicles = ScreenDataController(
         session: session,
         loader: loadVehicles,
         retainOnError: true,
         allowOfflineRetention: true,
       ),
       bookings = ScreenDataController(
         session: session,
         loader: loadBookings,
         retainOnError: true,
         allowOfflineRetention: true,
       ),
       unread = ScreenDataController(session: session, loader: loadUnread) {
    for (final controller in [vehicles, bookings, unread]) {
      controller.addListener(_dataChanged);
    }
    _dataSessionVersion = session.version;
    session.addListener(_sessionChanged);
  }

  final ConfirmedSession session;
  final HomeEvents events;
  final _lastPhases = <HomeDataSection, ReadPhase>{};
  final AppNavigationController navigation;
  final ScreenDataController<String, HomeVehicles> vehicles;
  final ScreenDataController<String, List<HomeBooking>> bookings;
  final ScreenDataController<String, bool> unread;
  HomeCategory _category = HomeCategory.roadside;
  String? _selectedVehicleId;
  OnboardingManualLocation? _location;
  int _generation = 0;
  late int _dataSessionVersion = session.version;
  bool _disposed = false;

  HomeCategory get category => _category;
  bool get isGuest => session.accountId == null;
  bool get _currentSession => _dataSessionVersion == session.version;
  OnboardingManualLocation? get location => _currentSession ? _location : null;
  bool get hasUnread =>
      _currentSession && !isGuest && unread.state.currentData == true;
  HomeVehicle? get vehicle {
    if (isGuest || !_currentSession) return null;
    final data = vehicles.state.data;
    if (data == null) return null;
    return data.vehicles.where((v) => v.id == _selectedVehicleId).firstOrNull ??
        data.vehicles.where((v) => v.id == data.defaultId).firstOrNull ??
        data.vehicles.firstOrNull;
  }

  List<HomeBooking> get activeBookings => isGuest || !_currentSession
      ? const []
      : List.unmodifiable(bookings.state.data ?? const []);

  /// PRD priority: in-progress roadside, nearest confirmed appointment,
  /// then latest updated active request. Exact ties retain supplied order;
  /// authoritative tie-break and status mappings are still owner contracts.
  HomeBooking? get featuredBooking {
    HomeBooking? best;
    for (final candidate in activeBookings) {
      if (best == null || _compareBooking(candidate, best) < 0) {
        best = candidate;
      }
    }
    return best;
  }

  int _rank(HomeBooking booking) => booking.inProgressRoadside
      ? 0
      : booking.confirmedAppointment != null
      ? 1
      : 2;
  int _compareBooking(HomeBooking a, HomeBooking b) {
    final rank = _rank(a).compareTo(_rank(b));
    if (rank != 0) return rank;
    if (_rank(a) == 0) return 0;
    if (_rank(a) == 1) {
      return a.confirmedAppointment!.compareTo(b.confirmedAppointment!);
    }
    return b.updatedAt.compareTo(a.updatedAt);
  }

  Future<void> load() async {
    if (_disposed || isGuest) return;
    final generation = _generation;
    await Future.wait([retryVehicles(), retryBookings(), retryUnread()]);
    if (!_disposed && generation == _generation) syncNavigationContext();
  }

  Future<void> retryVehicles() => vehicles.load('home-vehicles');
  Future<void> retryBookings() => bookings.load('home-active-bookings');
  Future<void> retryUnread() => unread.load('home-unread');

  void selectCategory(HomeCategory value) {
    if (value == _category) return;
    _category = value;
    syncNavigationContext();
    notifyListeners();
  }

  void selectVehicle(String id) {
    if (isGuest ||
        !_currentSession ||
        vehicles.state.currentData?.vehicles.any((v) => v.id == id) != true) {
      return;
    }
    _selectedVehicleId = id;
    syncNavigationContext();
    notifyListeners();
  }

  void setLocation(
    OnboardingManualLocation location, {
    required int sessionVersion,
  }) {
    if (_disposed || session.version != sessionVersion) return;
    _location = location;
    events.record(HomeEventKind.locationSelection, HomeEventOutcome.success);
    notifyListeners();
  }

  void syncNavigationContext() => navigation.updateHomeContext((
    category: _category,
    vehicleId: vehicles.state.currentData == null ? null : vehicle?.id,
    activeBooking: bookings.state.currentData == null
        ? null
        : featuredBooking?.reference,
  ));

  void _dataChanged() {
    if (_disposed || !_currentSession) return;
    final phases = {
      HomeDataSection.vehicles: vehicles.state.phase,
      HomeDataSection.bookings: bookings.state.phase,
      HomeDataSection.notifications: unread.state.phase,
    };
    for (final entry in phases.entries) {
      final previous = _lastPhases[entry.key];
      if (previous == entry.value) continue;
      _lastPhases[entry.key] = entry.value;
      if (entry.value == ReadPhase.initial) continue;
      final outcome = switch (entry.value) {
        ReadPhase.loading =>
          previous == null || previous == ReadPhase.initial
              ? HomeEventOutcome.entry
              : HomeEventOutcome.recovery,
        ReadPhase.refreshing => HomeEventOutcome.recovery,
        ReadPhase.success || ReadPhase.empty => HomeEventOutcome.success,
        _ => HomeEventOutcome.failure,
      };
      events.record(HomeEventKind.sectionLoad, outcome, entry.key);
    }
    syncNavigationContext();
    notifyListeners();
  }

  void _sessionChanged() {
    _generation++;
    _dataSessionVersion = session.version;
    _selectedVehicleId = null;
    _location = null;
    _lastPhases.clear();
    notifyListeners();
    // Allow the owning navigation coordinator to finish replacing its routes.
    final generation = _generation;
    scheduleMicrotask(() {
      if (!_disposed && generation == _generation) unawaited(load());
    });
  }

  @override
  void dispose() {
    _disposed = true;
    session.removeListener(_sessionChanged);
    for (final controller in [vehicles, bookings, unread]) {
      controller.removeListener(_dataChanged);
      controller.dispose();
    }
    super.dispose();
  }
}
