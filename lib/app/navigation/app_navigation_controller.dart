import 'package:flutter/foundation.dart';

import 'app_route.dart';

/// The application supplies its access policy. These are local routing
/// outcomes, not an API or authentication contract.
enum RouteAccess { public, signInRequired, unavailable }

enum RecordAccess { authorized, missing, unauthorized, unavailable }

typedef RouteAccessPolicy = RouteAccess Function(AppRoute route);
typedef RouteAuthorizationPolicy = bool Function(
  AppRoute route,
  String accountId,
);
typedef RecordAccessResolver = Future<RecordAccess> Function(
  RecordReference reference,
  String? accountId,
);

enum NavigationOutcome { opened, signInRequired, recovery, ignored }

@immutable
class NavigationEntry {
  const NavigationEntry({
    required this.id,
    required this.route,
    this.returnFocus,
    this.isPrimarySelection = false,
  });

  final int id;
  final AppRoute route;
  final bool isPrimarySelection;

  /// An internal identifier supplied by the originating screen. External
  /// links never supply this value.
  final String? returnFocus;
}

typedef NavigationRestoration = ({int entryId, String? focusKey, int sequence});

class _PendingIntent {
  const _PendingIntent(
    this.route,
    this.originId,
    this.returnFocus, {
    required this.primarySelection,
    required this.preservePrimaryOrigin,
  });

  final AppRoute route;
  final int originId;
  final String? returnFocus;
  final bool primarySelection, preservePrimaryOrigin;
}

/// Shared application route coordinator. The caller supplies verified access
/// rules and record lookup. It publishes a navigation stack for a Flutter host,
/// independently of screen implementations and the Design System.
class AppNavigationController extends ChangeNotifier {
  AppNavigationController({
    required this._accessPolicy,
    required this._resolveRecord,
    this.authorizeAction,
    String? initialAccountId,
  }) : _accountId = _accountOrGuest(initialAccountId);

  final RouteAccessPolicy _accessPolicy;
  final RecordAccessResolver _resolveRecord;

  /// Feature-owned authorization for protected actions in a confirmed session.
  final RouteAuthorizationPolicy? authorizeAction;
  final _entries = <NavigationEntry>[
    const NavigationEntry(id: 0, route: AppRoute.home()),
  ];
  HomeNavigationContext _homeContext = (
    category: HomeCategory.roadside,
    vehicleId: null,
    activeBooking: null,
  );
  String? _accountId;
  _PendingIntent? _pendingSignIn;
  AppRoute? _resolving;
  NavigationRestoration? _restoration;
  int _nextEntryId = 1;
  int _requestGeneration = 0;
  int _restoreSequence = 0;
  bool _disposed = false;

  List<NavigationEntry> get entries => List.unmodifiable(_entries);
  NavigationEntry get current => _entries.last;
  NavigationEntry get primaryEntry => _entries.lastWhere(
    (entry) => entry.isPrimarySelection,
    orElse: () => _entries.first,
  );
  HomeNavigationContext get homeContext => _homeContext;
  String? get accountId => _accountId;
  NavigationRestoration? get restoration => _restoration;
  bool get isResolving => _resolving != null;
  AppRoute? get pendingDestination => _pendingSignIn?.route;

  /// The Home feature owns the permitted context and its values. Existing
  /// record routes keep their own immutable reference.
  void updateHomeContext(HomeNavigationContext context) {
    if (_disposed || current.route.destination != AppDestination.home) return;
    if (context == _homeContext) return;
    _homeContext = context;
    notifyListeners();
  }

  /// Host entry points use this single contract resolver.
  Future<NavigationOutcome> open(AppRoute route, {String? returnFocus}) {
    if (_disposed || current.route.destination == AppDestination.signIn) {
      return SynchronousFuture(NavigationOutcome.ignored);
    }
    if (route == current.route || route == _resolving) {
      return SynchronousFuture(NavigationOutcome.ignored);
    }
    if (route.destination == AppDestination.home) {
      returnHome();
      return SynchronousFuture(NavigationOutcome.opened);
    }
    if (route.destination == AppDestination.signIn && _accountId != null) {
      return SynchronousFuture(NavigationOutcome.ignored);
    }
    return _open(route, returnFocus);
  }

  /// Select a primary root without pushing a presentation route. The existing
  /// policy still controls access and protected sign-in resumption. A bottom
  /// tab selection replaces the prior tab history; a root shortcut can retain
  /// its actual origin for Back.
  Future<NavigationOutcome> selectPrimary(
    AppRoute route, {
    String? returnFocus,
    bool preserveOrigin = false,
  }) {
    if (_disposed ||
        !route.isPrimaryDestination ||
        current.route.destination == AppDestination.signIn ||
        (current.id == primaryEntry.id && route == current.route)) {
      return SynchronousFuture(NavigationOutcome.ignored);
    }
    if (route.destination == AppDestination.home) {
      returnHome();
      return SynchronousFuture(NavigationOutcome.opened);
    }
    return _open(
      route,
      returnFocus,
      primarySelection: true,
      preservePrimaryOrigin: preserveOrigin && current.id == primaryEntry.id,
    );
  }

  /// The Notifications/links adapter supplies a decoded reference or an
  /// invalid/expired outcome. External input cannot choose its return origin;
  /// the active internal stack determines where Back returns. An internal
  /// host may supply its own focus key for the initiating control.
  Future<NavigationOutcome> openNotification(
    RecordReference? reference, {
    bool expired = false,
    String? returnFocus,
  }) => open(
    reference == null || expired
        ? const AppRoute.recovery()
        : AppRoute.tracking(reference),
    returnFocus: returnFocus,
  );

  Future<NavigationOutcome> _open(
    AppRoute route,
    String? returnFocus, {
    bool primarySelection = false,
    bool preservePrimaryOrigin = false,
  }) async {
    final generation = ++_requestGeneration;
    _resolving = null;
    _restoration = null;

    if (!route.hasValidArguments ||
        route.destination == AppDestination.recovery) {
      return _recover(returnFocus);
    }
    if (route.destination == AppDestination.signIn) {
      _push(route, returnFocus);
      return NavigationOutcome.opened;
    }

    final RouteAccess access;
    try {
      access = _accessPolicy(route);
    } on Object {
      return _recover(returnFocus);
    }
    if (access == RouteAccess.unavailable) return _recover(returnFocus);
    if (access == RouteAccess.signInRequired && _accountId == null) {
      _pendingSignIn = _PendingIntent(
        route,
        current.id,
        returnFocus,
        primarySelection: primarySelection,
        preservePrimaryOrigin: preservePrimaryOrigin,
      );
      _push(const AppRoute.signIn(), returnFocus);
      return NavigationOutcome.signInRequired;
    }
    if (access == RouteAccess.signInRequired && authorizeAction != null) {
      try {
        if (!authorizeAction!(route, _accountId!)) {
          return _recover(returnFocus);
        }
      } on Object {
        return _recover(returnFocus);
      }
    }
    if (route.record case final reference?) {
      final accountId = _accountId;
      _resolving = route;
      notifyListeners();
      if (_disposed || generation != _requestGeneration) {
        return NavigationOutcome.ignored;
      }
      RecordAccess result;
      try {
        result = await _resolveRecord(reference, accountId);
      } on Object {
        result = RecordAccess.unavailable;
      }
      // Back, another request, or a session change invalidates this reply.
      if (_disposed || generation != _requestGeneration) {
        return NavigationOutcome.ignored;
      }
      _resolving = null;
      if (result != RecordAccess.authorized) return _recover(returnFocus);
    }
    if (primarySelection && !preservePrimaryOrigin) {
      _entries.removeRange(1, _entries.length);
    }
    _push(route, returnFocus, primarySelection: primarySelection);
    return NavigationOutcome.opened;
  }

  /// Called by the host only after its authentication flow confirms success.
  /// No OTP, account login mechanism or credential is owned by this layer.
  Future<NavigationOutcome> completeSignIn(
    String accountId, {
    int? expectedEntryId,
  }) async {
    if (_disposed ||
        current.route.destination != AppDestination.signIn ||
        (expectedEntryId != null && current.id != expectedEntryId) ||
        accountId.trim().isEmpty) {
      return NavigationOutcome.ignored;
    }
    final authEntry = current;
    final pending = _pendingSignIn;
    _invalidateLookup();
    _pendingSignIn = null;
    _accountId = accountId;
    _entries.removeLast();

    if (pending == null || pending.originId != current.id) {
      _recordRestoration(authEntry);
      notifyListeners();
      return NavigationOutcome.opened;
    }
    // Evaluate the policy and authorization again with the confirmed account.
    return _open(
      pending.route,
      pending.returnFocus,
      primarySelection: pending.primarySelection,
      preservePrimaryOrigin: pending.preservePrimaryOrigin,
    );
  }

  /// A session replacement invalidates every private route and pending reply,
  /// even if the account identifier happens to be the same. The fixture's
  /// safe landing retains only the public Home category.
  void replaceSession(String? accountId) {
    if (_disposed) return;
    _invalidateLookup();
    _pendingSignIn = null;
    _restoration = null;
    _accountId = _accountOrGuest(accountId);
    _homeContext = (
      category: _homeContext.category,
      vehicleId: null,
      activeBooking: null,
    );
    _entries
      ..clear()
      ..add(NavigationEntry(id: _nextEntryId++, route: const AppRoute.home()));
    notifyListeners();
  }

  bool back() {
    if (_disposed) return false;
    if (isResolving) {
      _invalidateLookup();
      notifyListeners();
      return true;
    }
    if (_entries.length == 1) return false;
    _popCurrent();
    return true;
  }

  /// Reconciles a native Navigator pop that has already removed its page.
  /// A delayed callback from an earlier stack must not remove its successor.
  void pageRemoved(int entryId) {
    if (_disposed || _entries.length == 1 || current.id != entryId) return;
    _popCurrent();
  }

  void _popCurrent() {
    final leaving = _entries.removeLast();
    if (leaving.route.destination == AppDestination.signIn) {
      _pendingSignIn = null;
    }
    _invalidateLookup();
    _recordRestoration(leaving);
    notifyListeners();
  }

  /// A deliberate return to Home differs from a one-level Back action.
  void returnHome() {
    if (_disposed) return;
    _invalidateLookup();
    _pendingSignIn = null;
    if (_entries.length > 1) {
      final firstDeparture = _entries[1];
      _entries.removeRange(1, _entries.length);
      _recordRestoration(firstDeparture);
    }
    notifyListeners();
  }

  void _push(
    AppRoute route,
    String? returnFocus, {
    bool primarySelection = false,
  }) {
    _restoration = null;
    _entries.add(
      NavigationEntry(
        id: _nextEntryId++,
        route: route,
        returnFocus: returnFocus,
        isPrimarySelection: primarySelection,
      ),
    );
    notifyListeners();
  }

  NavigationOutcome _recover(String? returnFocus) {
    // Missing, invalid, unauthorized and lookup failures all reach a route
    // that contains no attempted record reference or private metadata.
    if (current.route.destination == AppDestination.recovery) {
      notifyListeners();
    } else {
      _push(const AppRoute.recovery(), returnFocus);
    }
    return NavigationOutcome.recovery;
  }

  void _recordRestoration(NavigationEntry leaving) {
    _restoration = (
      entryId: current.id,
      focusKey: leaving.returnFocus,
      sequence: ++_restoreSequence,
    );
  }

  void _invalidateLookup() {
    _requestGeneration++;
    _resolving = null;
  }

  static String? _accountOrGuest(String? accountId) =>
      accountId?.trim().isNotEmpty == true ? accountId : null;

  @override
  void dispose() {
    _disposed = true;
    _invalidateLookup();
    _pendingSignIn = null;
    super.dispose();
  }
}
