import 'dart:async';

import 'package:dio/dio.dart';

import '../storage/session_store.dart';
import 'api_envelope.dart';
import 'api_exception.dart';
import 'json.dart';

abstract final class RequestFlags {
  static const auth = 'kz.auth';
  static const retried = 'kz.retried';
  static const idempotencyKey = 'kz.idempotency_key';
}

class DeviceHeadersInterceptor extends Interceptor {
  DeviceHeadersInterceptor(this._store);

  final SessionStore _store;

  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    options.headers['Accept'] = 'application/json';
    options.headers['X-Device-Id'] = await _store.deviceId();
    final key = options.extra[RequestFlags.idempotencyKey];
    if (key is String && key.isNotEmpty) options.headers['Idempotency-Key'] = key;
    handler.next(options);
  }
}

typedef SessionExpiredCallback = void Function(ApiException reason);

class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required this._dio,
    required this._refreshDio,
    required this._store,
    required this.onSessionExpired,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static const refreshableCodes = {'token_expired', 'token_invalid'};
  static const terminalCodes = {'session_revoked', 'unauthenticated', 'account_banned', 'account_suspended'};
  static const _refreshMargin = Duration(seconds: 30);

  final Dio _dio;
  final Dio _refreshDio;
  final SessionStore _store;
  final SessionExpiredCallback onSessionExpired;
  final DateTime Function() _clock;
  Future<AuthTokens?>? _inFlight;

  bool _needsAuth(RequestOptions options) => options.extra[RequestFlags.auth] != false;

  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    if (!_needsAuth(options)) return handler.next(options);
    var tokens = await _store.readTokens();
    final expires = tokens?.accessExpiresAt;
    if (tokens != null && expires != null && _clock().toUtc().isAfter(expires.subtract(_refreshMargin))) {
      try {
        tokens = await refresh(tokens);
      } on ApiException catch (e) {
        if (e.kind == ApiErrorKind.unauthorized) {
          return handler.reject(
            DioException(
              requestOptions: options,
              response: _syntheticResponse(options, e),
              type: DioExceptionType.badResponse,
              error: e,
            ),
          );
        }
      }
    }
    if (tokens != null) options.headers['Authorization'] = 'Bearer ${tokens.accessToken}';
    handler.next(options);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final response = err.response;
    final options = err.requestOptions;
    if (response == null || !_needsAuth(options)) return handler.next(err);
    final code = _codeOf(response.data);
    if (response.statusCode == 403 && terminalCodes.contains(code)) {
      await _expire(response);
      return handler.next(err);
    }
    if (response.statusCode != 401) return handler.next(err);
    final current = await _store.readTokens();
    if (current == null || options.extra[RequestFlags.retried] == true || !refreshableCodes.contains(code)) {
      if (current != null) await _expire(response);
      return handler.next(err);
    }
    final sentToken = (options.headers['Authorization'] as String?)?.replaceFirst('Bearer ', '');
    try {
      final fresh = sentToken != null && sentToken != current.accessToken ? current : await refresh(current);
      if (fresh == null) return handler.next(err);
      options.headers['Authorization'] = 'Bearer ${fresh.accessToken}';
      options.extra[RequestFlags.retried] = true;
      final retried = await _dio.fetch<Object?>(options);
      return handler.resolve(retried);
    } on DioException catch (e) {
      return handler.next(e);
    } on ApiException catch (e) {
      return handler.next(
        DioException(requestOptions: options, response: response, type: DioExceptionType.badResponse, error: e),
      );
    }
  }

  Future<AuthTokens?> refresh(AuthTokens current) {
    return _inFlight ??= _doRefresh(current).whenComplete(() => _inFlight = null);
  }

  Future<AuthTokens?> _doRefresh(AuthTokens current) async {
    try {
      final res = await _refreshDio.post<Object?>(
        '/auth/refresh',
        data: {'refresh_token': current.refreshToken},
        options: Options(extra: {RequestFlags.auth: false}),
      );
      final envelope = ApiEnvelope.fromJson(res.data);
      final tokens = parseTokens(asMap(envelope.data)['tokens']);
      if (tokens == null) throw ApiException.parse();
      await _store.writeTokens(tokens);
      return tokens;
    } on DioException catch (e) {
      final res = e.response;
      if (res != null && (res.statusCode == 401 || res.statusCode == 422)) {
        final error = _exceptionOf(res);
        await _store.clearTokens();
        onSessionExpired(error);
        throw error;
      }
      final inner = e.error;
      if (inner is ApiException) throw inner;
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout) {
        throw ApiException.timeout();
      }
      throw ApiException.network();
    }
  }

  Future<void> _expire(Response<Object?> response) async {
    await _store.clearTokens();
    onSessionExpired(_exceptionOf(response));
  }

  ApiException _exceptionOf(Response<Object?> response) {
    try {
      return ApiEnvelope.fromJson(response.data).toException(statusCode: response.statusCode);
    } on ApiException {
      return ApiException(
        kind: ApiErrorKind.unauthorized,
        message: 'نشست شما به پایان رسید. لطفاً دوباره وارد شوید.',
        statusCode: response.statusCode,
      );
    }
  }

  Response<Object?> _syntheticResponse(RequestOptions options, ApiException e) => Response<Object?>(
    requestOptions: options,
    statusCode: 401,
    data: {
      'success': false,
      'message': e.message,
      'data': null,
      'errors': null,
      'code': e.code,
      'request_id': e.requestId,
    },
  );

  static String? _codeOf(Object? data) => asStringOrNull(asMapOrNull(data)?['code']);
}

AuthTokens? parseTokens(Object? raw) {
  final json = asMapOrNull(raw);
  if (json == null) return null;
  final access = asStringOrNull(json['access_token']);
  final refresh = asStringOrNull(json['refresh_token']);
  if (access == null || refresh == null) return null;
  return AuthTokens(
    accessToken: access,
    refreshToken: refresh,
    sessionId: asString(json['session_id']),
    accessExpiresAt: asDate(json['access_expires_at']),
  );
}
