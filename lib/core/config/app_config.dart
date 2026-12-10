abstract final class AppConfig {
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://192.168.1.7:8000/api/v1',
  );
  static const String appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '1.0.0');

  // Transport security. Every key below is read at compile time from
  // `--dart-define`; the key names must stay exactly as written (they are not
  // affected by --obfuscate). See docs/SECURITY.md.

  /// `PINNING_ENABLED=true` turns on SPKI pinning. Has no effect without a
  /// valid pin in [apiPins].
  static const bool pinningEnabled = bool.fromEnvironment('PINNING_ENABLED');

  /// `API_PINS`: comma separated base64 SHA-256 SPKI pins, `sha256/` prefix
  /// optional. Ship at least two: the live key and a backup key.
  static const String apiPins = String.fromEnvironment('API_PINS');

  /// `API_PINNED_HOSTS`: comma separated hosts to pin. Defaults to the host
  /// of [apiBaseUrl].
  static const String pinnedHosts = String.fromEnvironment('API_PINNED_HOSTS');

  /// `BLOCK_PROXY=false` lets a pinned build run while a system/HTTP proxy is
  /// set. Only consulted while pinning is active.
  static const bool blockProxy = bool.fromEnvironment('BLOCK_PROXY', defaultValue: true);

  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 25);
  static const Duration sendTimeout = Duration(seconds: 60);

  static bool get isConfigured => normalizedBaseUrl.isNotEmpty;

  static String get normalizedBaseUrl {
    final value = apiBaseUrl.trim();
    if (value.isEmpty) return '';
    return value.endsWith('/') ? value.substring(0, value.length - 1) : value;
  }

  static String fileUrl(String fileId) => '$normalizedBaseUrl/files/$fileId';
}
