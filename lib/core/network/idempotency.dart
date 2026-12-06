import 'dart:convert';

import '../storage/session_store.dart';

class IdempotentAction {
  String? _key;
  String? _fingerprint;

  String keyFor(Object? body) {
    final fingerprint = jsonEncode(body);
    if (_key == null || fingerprint != _fingerprint) {
      _key = randomToken(32);
      _fingerprint = fingerprint;
    }
    return _key!;
  }

  void reset() {
    _key = null;
    _fingerprint = null;
  }
}
