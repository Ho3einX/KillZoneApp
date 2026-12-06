abstract final class AppConfig {
  static const String apiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const String appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '1.0.0');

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
