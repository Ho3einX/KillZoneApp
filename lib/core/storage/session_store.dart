import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AuthTokens {
  const AuthTokens({
    required this.accessToken,
    required this.refreshToken,
    required this.sessionId,
    required this.accessExpiresAt,
  });

  final String accessToken;
  final String refreshToken;
  final String sessionId;
  final DateTime? accessExpiresAt;
}

abstract interface class SessionStore {
  Future<AuthTokens?> readTokens();
  Future<void> writeTokens(AuthTokens tokens);
  Future<void> clearTokens();
  Future<String> deviceId();
}

/// Hardened options for every secure-storage read/write in the app.
///
/// * Android: values are AES-256-GCM encrypted with a key wrapped by the
///   hardware-backed Android Keystore (flutter_secure_storage 10+ replaced the
///   deprecated Jetpack EncryptedSharedPreferences with this scheme). Backups do
///   not carry the data across devices (`migrateWithBackup: false`), and an
///   unreadable store (e.g. restored without its Keystore key) is reset instead
///   of crashing.
/// * iOS: Keychain items are readable after the first unlock following a reboot
///   (so a background token refresh works) and never leave this device
///   (`first_unlock_this_device`, not synced to iCloud Keychain). Items written
///   by older builds with the default `unlocked` level are still found: the
///   plugin searches every accessibility level on read.
const kSecureStorage = FlutterSecureStorage(
  aOptions: AndroidOptions(resetOnError: true, migrateOnAlgorithmChange: true, migrateWithBackup: false),
  iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device, synchronizable: false),
);

class SecureSessionStore implements SessionStore {
  SecureSessionStore([FlutterSecureStorage? storage]) : _storage = storage ?? kSecureStorage;

  static const _kAccess = 'kz.access_token';
  static const _kRefresh = 'kz.refresh_token';
  static const _kSession = 'kz.session_id';
  static const _kExpires = 'kz.access_expires_at';
  static const _kDevice = 'kz.device_id';

  final FlutterSecureStorage _storage;
  AuthTokens? _cache;
  bool _loaded = false;
  String? _deviceId;

  @override
  Future<AuthTokens?> readTokens() async {
    if (_loaded) return _cache;
    final values = await _storage.readAll();
    final access = values[_kAccess];
    final refresh = values[_kRefresh];
    _cache = access == null || refresh == null
        ? null
        : AuthTokens(
            accessToken: access,
            refreshToken: refresh,
            sessionId: values[_kSession] ?? '',
            accessExpiresAt: DateTime.tryParse(values[_kExpires] ?? ''),
          );
    _loaded = true;
    return _cache;
  }

  @override
  Future<void> writeTokens(AuthTokens tokens) async {
    _cache = tokens;
    _loaded = true;
    await _storage.write(key: _kAccess, value: tokens.accessToken);
    await _storage.write(key: _kRefresh, value: tokens.refreshToken);
    await _storage.write(key: _kSession, value: tokens.sessionId);
    await _storage.write(key: _kExpires, value: tokens.accessExpiresAt?.toIso8601String() ?? '');
  }

  @override
  Future<void> clearTokens() async {
    _cache = null;
    _loaded = true;
    for (final key in const [_kAccess, _kRefresh, _kSession, _kExpires]) {
      await _storage.delete(key: key);
    }
  }

  @override
  Future<String> deviceId() async {
    final cached = _deviceId;
    if (cached != null) return cached;
    final stored = await _storage.read(key: _kDevice);
    if (stored != null && stored.isNotEmpty) return _deviceId = stored;
    final created = randomToken(32);
    await _storage.write(key: _kDevice, value: created);
    return _deviceId = created;
  }
}

const _alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';

String randomToken(int length) {
  final random = Random.secure();
  return List.generate(length, (_) => _alphabet[random.nextInt(_alphabet.length)]).join();
}
