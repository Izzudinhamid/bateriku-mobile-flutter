import 'package:flutter/foundation.dart';

import 'confirmed_session.dart';

/// Normalized client outcomes. Only an owning adapter can interpret a service
/// response as a value, confirmed empty result, or one of these failures.
enum ReadFailure { error, offline, unavailable, unauthorized, unknown }

sealed class ReadOutcome<T extends Object> {
  const ReadOutcome();
}

final class ReadValue<T extends Object> extends ReadOutcome<T> {
  const ReadValue(this.value);
  final T value;
}

final class ReadEmpty<T extends Object> extends ReadOutcome<T> {
  const ReadEmpty();
}

final class ReadFailed<T extends Object> extends ReadOutcome<T> {
  const ReadFailed(this.reason);
  final ReadFailure reason;
}

enum ReadPhase {
  initial,
  loading,
  refreshing,
  success,
  empty,
  error,
  offline,
  unavailable,
  unauthorized,
  unknown,
}

@immutable
class ScreenData<T extends Object> {
  const ScreenData._(this.phase, [this.data]);

  const ScreenData.initial() : this._(ReadPhase.initial);

  final ReadPhase phase;

  /// May be retained for display. Only currentData is suitable for a consumer
  /// that requires a confirmed current response, such as a booking action.
  final T? data;

  T? get currentData => phase == ReadPhase.success ? data : null;
  bool get isRetained => data != null && phase != ReadPhase.success;
  bool get isBusy =>
      phase == ReadPhase.loading || phase == ReadPhase.refreshing;
}

typedef ReadLoader<K extends Object, T extends Object> =
    Future<ReadOutcome<T>> Function(K key, String? accountId);

/// One independently retryable resource or section. A caller chooses a stable
/// resource key and supplies an authorized, normalized reader. Key changes,
/// newer requests, reset, disposal and session replacement reject late results.
/// Public resources omit session. Private resources must supply it.
class ScreenDataController<K extends Object, T extends Object>
    extends ChangeNotifier {
  ScreenDataController({
    required this._loader,
    ConfirmedSession? session,
    this.retainOnError = false,
    this.allowOfflineRetention = false,
  }) : _session = session,
       _sessionVersion = session?.version {
    _session?.addListener(_sessionChanged);
  }

  final ReadLoader<K, T> _loader;
  final ConfirmedSession? _session;
  final bool retainOnError;
  final bool allowOfflineRetention;
  int? _sessionVersion;
  int _request = 0;
  bool _disposed = false;
  K? _key;
  ScreenData<T> _state = const ScreenData.initial();

  bool get _sessionMatches => _sessionVersion == _session?.version;
  ScreenData<T> get state =>
      _sessionMatches ? _state : const ScreenData.initial();
  K? get key => _sessionMatches ? _key : null;

  Future<void> load(K key) async {
    if (_disposed) return;
    if (!_sessionMatches) _clearForSession();
    final request = ++_request;
    final account = _session?.accountId;
    final sameResource = _key == key;
    final retained = sameResource ? _state.data : null;
    final refreshing =
        sameResource && (retained != null || _state.phase == ReadPhase.empty);
    _key = key;
    if (_session != null && account == null) {
      _key = null;
      _publish(const ScreenData._(ReadPhase.unauthorized));
      return;
    }
    _publish(
      ScreenData._(
        refreshing ? ReadPhase.refreshing : ReadPhase.loading,
        retained,
      ),
    );
    if (!_isCurrent(request)) return;

    ReadOutcome<T> result;
    try {
      result = await _loader(key, account);
    } on Object {
      // A thrown transport or adapter error has no safe payload for the UI.
      result = const ReadFailed(ReadFailure.error);
    }
    if (!_isCurrent(request)) return;
    if (result case ReadFailed<T>(reason: ReadFailure.unauthorized)) {
      _key = null;
    }
    _publish(switch (result) {
      ReadValue<T>(:final value) => ScreenData._(ReadPhase.success, value),
      ReadEmpty<T>() => const ScreenData._(ReadPhase.empty),
      ReadFailed<T>(:final reason) => _failure(reason, retained),
    });
  }

  ScreenData<T> _failure(ReadFailure failure, T? retained) => switch (failure) {
    ReadFailure.error => ScreenData._(
      ReadPhase.error,
      retainOnError ? retained : null,
    ),
    ReadFailure.offline => ScreenData._(
      ReadPhase.offline,
      allowOfflineRetention ? retained : null,
    ),
    ReadFailure.unavailable => const ScreenData._(ReadPhase.unavailable),
    ReadFailure.unauthorized => const ScreenData._(ReadPhase.unauthorized),
    ReadFailure.unknown => const ScreenData._(ReadPhase.unknown),
  };

  bool _isCurrent(int request) =>
      !_disposed && _sessionMatches && _request == request;

  void _publish(ScreenData<T> state) {
    _state = state;
    notifyListeners();
  }

  void reset() {
    if (_disposed) return;
    _request++;
    _key = null;
    _publish(const ScreenData.initial());
  }

  void _clearForSession() {
    _sessionVersion = _session?.version;
    _request++;
    _key = null;
    _state = const ScreenData.initial();
  }

  void _sessionChanged() {
    _clearForSession();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _request++;
    _session?.removeListener(_sessionChanged);
    super.dispose();
  }
}
