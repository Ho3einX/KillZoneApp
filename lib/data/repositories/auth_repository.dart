import 'dart:io';

import '../../core/config/app_config.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/interceptors.dart';
import '../../core/network/json.dart';
import '../../core/storage/session_store.dart';
import '../models/misc.dart';
import '../models/user.dart';

sealed class OtpVerification {
  const OtpVerification();
}

class OtpAuthenticated extends OtpVerification {
  const OtpAuthenticated(this.tokens);

  final AuthTokens tokens;
}

class OtpRegistrationRequired extends OtpVerification {
  const OtpRegistrationRequired({required this.registrationToken, this.expiresAt});

  final String registrationToken;
  final DateTime? expiresAt;
}

class RegistrationInput {
  const RegistrationInput({
    required this.registrationToken,
    required this.codmUid,
    required this.codmUsername,
    required this.phone,
  });

  final String registrationToken;
  final String codmUid;
  final String codmUsername;
  final String phone;
}

class AuthRepository {
  AuthRepository(this._api);

  final ApiClient _api;

  static Map<String, Object?> get deviceFields => {
    'device_name': Platform.isAndroid ? 'Android' : Platform.operatingSystem,
    'os': Platform.operatingSystem,
    'os_version': Platform.operatingSystemVersion.length > 30
        ? Platform.operatingSystemVersion.substring(0, 30)
        : Platform.operatingSystemVersion,
    'app_version': AppConfig.appVersion,
  };

  Future<SystemInfo> systemInfo() async =>
      (await _api.get('/system/info', authenticated: false, parse: (d) => SystemInfo.fromJson(asMap(d)))).data;

  Future<Duration> requestOtp(String email) async {
    final res = await _api.post(
      '/auth/otp/request',
      authenticated: false,
      body: {'email': email},
      parse: (d) => Duration(seconds: asInt(asMap(d)['resend_hint_seconds'], 60)),
    );
    return res.data;
  }

  Future<OtpVerification> verifyOtp(String email, String code) async {
    final res = await _api.post(
      '/auth/otp/verify',
      authenticated: false,
      body: {'email': email, 'code': code, ...deviceFields},
      parse: (d) {
        final json = asMap(d);
        if (asString(json['status']) == 'registration_required') {
          return OtpRegistrationRequired(
            registrationToken: asString(json['registration_token']),
            expiresAt: asDate(json['expires_at']),
          );
        }
        final tokens = parseTokens(json['tokens']);
        if (tokens == null) throw ApiException.parse();
        return OtpAuthenticated(tokens);
      },
    );
    final result = res.data;
    if (result is OtpAuthenticated) await _api.store.writeTokens(result.tokens);
    return result;
  }

  Future<Me> register(RegistrationInput input) async {
    final res = await _api.post(
      '/auth/register',
      authenticated: false,
      body: {
        'registration_token': input.registrationToken,
        'codm_uid': input.codmUid,
        'codm_username': input.codmUsername,
        'phone': input.phone,
        // The backend still requires `display_name` at sign-up. The app never
        // shows it, so it simply mirrors the in-game name.
        'display_name': input.codmUsername,
        ...deviceFields,
      },
      parse: (d) {
        final json = asMap(d);
        final tokens = parseTokens(json['tokens']);
        if (tokens == null) throw ApiException.parse();
        return (tokens, Me.fromJson(asMap(json['user'])));
      },
    );
    await _api.store.writeTokens(res.data.$1);
    return res.data.$2;
  }

  Future<void> logout() async {
    try {
      await _api.post('/auth/logout', parse: (_) {});
    } finally {
      await _api.store.clearTokens();
    }
  }

  Future<String> logoutAll() async {
    final res = await _api.post('/auth/logout-all', parse: (_) {});
    await _api.store.clearTokens();
    return res.message;
  }

  Future<bool> hasSession() async => await _api.store.readTokens() != null;
}
