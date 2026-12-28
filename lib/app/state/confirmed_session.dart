import 'package:flutter/foundation.dart';

/// A host-owned boundary for data belonging to a confirmed session. The host
/// supplies identity after authentication and calls replace on every session
/// change, including replacement with the same account. This is not Auth.
class ConfirmedSession extends ChangeNotifier {
  ConfirmedSession({String? accountId}) : _accountId = _normalize(accountId);

  String? _accountId;
  int _version = 0;

  String? get accountId => _accountId;
  int get version => _version;

  void replace(String? accountId) {
    _accountId = _normalize(accountId);
    _version++;
    notifyListeners();
  }

  static String? _normalize(String? accountId) =>
      accountId?.trim().isNotEmpty == true ? accountId : null;
}
