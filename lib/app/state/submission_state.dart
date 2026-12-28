import 'package:flutter/foundation.dart';

import 'confirmed_session.dart';

/// Normalized outcomes supplied by the owning transaction service. A retry
/// becomes available only when that owner confirms another attempt is allowed.
sealed class SubmissionOutcome<T extends Object> {
  const SubmissionOutcome();
}

final class SubmissionConfirmed<T extends Object> extends SubmissionOutcome<T> {
  const SubmissionConfirmed(this.value);
  final T value;
}

final class SubmissionRetryAllowed<T extends Object>
    extends SubmissionOutcome<T> {
  const SubmissionRetryAllowed();
}

final class SubmissionUncertain<T extends Object> extends SubmissionOutcome<T> {
  const SubmissionUncertain();
}

final class SubmissionDenied<T extends Object> extends SubmissionOutcome<T> {
  const SubmissionDenied();
}

enum SubmissionPhase {
  initial,
  submitting,
  uncertain,
  reconciling,
  retryAllowed,
  confirmed,
  unauthorized,
}

@immutable
class SubmissionState<T extends Object> {
  const SubmissionState._(this.phase, [this.confirmedData]);
  const SubmissionState.initial() : this._(SubmissionPhase.initial);

  final SubmissionPhase phase;
  final T? confirmedData;

  bool get isBusy =>
      phase == SubmissionPhase.submitting ||
      phase == SubmissionPhase.reconciling;
}

typedef SubmissionAction<K extends Object, T extends Object> =
    Future<SubmissionOutcome<T>> Function(K reference, String accountId);

/// One confirmed-session transaction. The feature supplies the stable attempt
/// reference, verified prerequisites and adapters. Server-side duplicate
/// prevention and persistence of uncertain attempts remain owner contracts.
class SubmissionController<K extends Object, T extends Object>
    extends ChangeNotifier {
  SubmissionController({
    required ConfirmedSession session,
    required this._submit,
    required this._reconcile,
  }) : _session = session,
       _sessionVersion = session.version {
    _session.addListener(_sessionChanged);
  }

  final ConfirmedSession _session;
  final SubmissionAction<K, T> _submit;
  final SubmissionAction<K, T> _reconcile;
  int _sessionVersion;
  int _request = 0;
  bool _disposed = false;
  K? _reference;
  SubmissionState<T> _state = const SubmissionState.initial();

  bool get _sessionMatches => _session.version == _sessionVersion;
  SubmissionState<T> get state =>
      _sessionMatches ? _state : const SubmissionState.initial();
  bool get canSubmit =>
      !_disposed &&
      _sessionMatches &&
      _session.accountId != null &&
      (state.phase == SubmissionPhase.initial ||
          state.phase == SubmissionPhase.retryAllowed);
  bool get canReconcile =>
      !_disposed &&
      _sessionMatches &&
      _session.accountId != null &&
      state.phase == SubmissionPhase.uncertain &&
      _reference != null;

  Future<void> submit(K reference) async {
    if (!canSubmit || (_reference != null && _reference != reference)) return;
    _reference = reference;
    await _perform(_submit, reference, SubmissionPhase.submitting);
  }

  Future<void> reconcile() async {
    if (!canReconcile) return;
    await _perform(_reconcile, _reference!, SubmissionPhase.reconciling);
  }

  Future<void> _perform(
    SubmissionAction<K, T> action,
    K reference,
    SubmissionPhase phase,
  ) async {
    final account = _session.accountId!;
    final request = ++_request;
    _publish(SubmissionState._(phase));
    if (!_isCurrent(request)) return;
    SubmissionOutcome<T> result;
    try {
      result = await action(reference, account);
    } on Object {
      // A failed transport does not establish that a write failed.
      result = const SubmissionUncertain();
    }
    if (!_isCurrent(request)) return;
    if (result is SubmissionDenied<T>) _reference = null;
    _publish(switch (result) {
      SubmissionConfirmed<T>(:final value) => SubmissionState._(
        SubmissionPhase.confirmed,
        value,
      ),
      SubmissionRetryAllowed<T>() => const SubmissionState._(
        SubmissionPhase.retryAllowed,
      ),
      SubmissionUncertain<T>() => const SubmissionState._(
        SubmissionPhase.uncertain,
      ),
      SubmissionDenied<T>() => const SubmissionState._(
        SubmissionPhase.unauthorized,
      ),
    });
  }

  bool _isCurrent(int request) =>
      !_disposed && _sessionMatches && _request == request;

  void _publish(SubmissionState<T> state) {
    _state = state;
    notifyListeners();
  }

  void _sessionChanged() {
    _sessionVersion = _session.version;
    _request++;
    _reference = null;
    _publish(const SubmissionState.initial());
  }

  @override
  void dispose() {
    _disposed = true;
    _request++;
    _session.removeListener(_sessionChanged);
    super.dispose();
  }
}
