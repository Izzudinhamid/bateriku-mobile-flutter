import 'dart:async';

import '../../../app/navigation/app_route.dart';
import '../../../app/state/confirmed_session.dart';
import '../../../app/state/screen_data.dart';

/// Normalized display data from the owning account and order adapters. These
/// types do not describe a production API, status enum or retention policy.
typedef AccountSummary = ({bool newCustomer, int points});

class AccountHistoryRecord {
  const AccountHistoryRecord({
    required this.reference,
    required this.title,
    required this.displayReference,
    required this.kind,
    required this.status,
    this.updatedLabel,
    this.statusMessage,
  });

  final RecordReference reference;
  final String title;
  final String displayReference;
  final String kind;
  final String status;
  final String? updatedLabel;
  final String? statusMessage;
}

/// The source identity and fulfilment context, never the title or timestamp,
/// identify an item. Keep the order supplied by the normalized reader.
List<AccountHistoryRecord> distinctHistory(
  Iterable<AccountHistoryRecord> records,
) {
  final seen = <RecordReference>{};
  return List.unmodifiable(
    records.where((record) => seen.add(record.reference)),
  );
}

/// Private reads are scoped to the confirmed session and independently
/// retryable. A session change invalidates even an in-flight refresh.
class AccountController {
  AccountController({
    required this.session,
    required ReadLoader<String, AccountSummary> loadSummary,
    required ReadLoader<String, List<AccountHistoryRecord>> loadHistory,
  }) : summary = ScreenDataController(loader: loadSummary, session: session),
       history = ScreenDataController(
         loader: (key, account) async {
           final result = await loadHistory(key, account);
           return switch (result) {
             ReadValue(:final value) when value.isNotEmpty => ReadValue(
               distinctHistory(value),
             ),
             // Only an explicitly acknowledged empty outcome means zero.
             ReadValue() => const ReadFailed(ReadFailure.unknown),
             _ => result,
           };
         },
         session: session,
         retainOnError: true,
         allowOfflineRetention: true,
       ) {
    session.addListener(_sessionChanged);
  }

  final ConfirmedSession session;
  final ScreenDataController<String, AccountSummary> summary;
  final ScreenDataController<String, List<AccountHistoryRecord>> history;
  bool _accountOpened = false;

  bool get isGuest => session.accountId == null;

  /// A mounted primary tab keeps its acknowledged summary when reselected.
  Future<void> ensureSummaryLoaded() async {
    if (!_accountOpened) await loadSummary();
  }

  Future<void> loadSummary() async {
    _accountOpened = true;
    if (!isGuest) await summary.load('account');
  }

  Future<void> loadHistory() async {
    if (!isGuest) await history.load('history');
  }

  void _sessionChanged() {
    if (_accountOpened && !isGuest) unawaited(loadSummary());
  }

  void dispose() {
    session.removeListener(_sessionChanged);
    summary.dispose();
    history.dispose();
  }
}
