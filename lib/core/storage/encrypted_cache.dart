import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'session_store.dart';

/// Minimal string key/value backend, so the cache can sit on any store
/// (secure storage, a file, shared preferences, memory in tests).
abstract interface class KeyValueBackend {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// [KeyValueBackend] over flutter_secure_storage with the app's hardened options.
class SecureStorageBackend implements KeyValueBackend {
  const SecureStorageBackend([this._storage = kSecureStorage]);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) => _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// In-memory backend (tests, or a cache that must never touch disk).
class MemoryKeyValueBackend implements KeyValueBackend {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

/// Encrypts values before they reach a non-secure store.
///
/// Rule for this app: any sensitive data that is cached outside
/// flutter_secure_storage (profile, wallet, ticket data written to a file or
/// preferences) must go through this class. Values are sealed with
/// AES-256-GCM; the 256-bit key is generated once with a CSPRNG and kept only
/// in [keyStore] (secure storage: Android Keystore / iOS Keychain). Each value
/// gets a fresh 96-bit nonce, and its slot name is bound in as associated
/// data, so a ciphertext copied to another slot or tampered with fails to open
/// and reads back as null (and is deleted).
class EncryptedCache {
  EncryptedCache({
    required this._data,
    this._keyStore = const SecureStorageBackend(),
    this.keyName = 'kz.cache_key.v1',
  });

  static const _prefix = 'kzc1:';

  final KeyValueBackend _data;
  final KeyValueBackend _keyStore;
  final String keyName;
  final AesGcm _cipher = AesGcm.with256bits();
  Future<SecretKey>? _key;

  Future<SecretKey> _loadKey() => _key ??= () async {
    final stored = await _keyStore.read(keyName);
    if (stored != null) {
      try {
        final bytes = base64.decode(stored);
        if (bytes.length == 32) return SecretKey(bytes);
      } on FormatException {
        // fall through and replace the corrupt key
      }
    }
    final fresh = await _cipher.newSecretKey();
    await _keyStore.write(keyName, base64.encode(await fresh.extractBytes()));
    return fresh;
  }();

  Future<void> write(String key, String plaintext) async {
    final box = await _cipher.encrypt(utf8.encode(plaintext), secretKey: await _loadKey(), aad: utf8.encode(key));
    await _data.write(key, _prefix + base64.encode(box.concatenation()));
  }

  Future<String?> read(String key) async {
    final stored = await _data.read(key);
    if (stored == null) return null;
    if (!stored.startsWith(_prefix)) {
      // Never hand back something that was not written by this class.
      await _data.delete(key);
      return null;
    }
    try {
      final box = SecretBox.fromConcatenation(
        base64.decode(stored.substring(_prefix.length)),
        nonceLength: _cipher.nonceLength,
        macLength: _cipher.macAlgorithm.macLength,
      );
      final clear = await _cipher.decrypt(box, secretKey: await _loadKey(), aad: utf8.encode(key));
      return utf8.decode(clear);
    } on SecretBoxAuthenticationError {
      await _data.delete(key);
      return null;
    } on FormatException {
      await _data.delete(key);
      return null;
    } on ArgumentError {
      await _data.delete(key);
      return null;
    }
  }

  Future<void> writeJson(String key, Object? value) => write(key, jsonEncode(value));

  Future<Object?> readJson(String key) async {
    final raw = await read(key);
    return raw == null ? null : jsonDecode(raw);
  }

  Future<void> delete(String key) => _data.delete(key);
}
