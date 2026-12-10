import 'dart:io';

import 'package:dio/dio.dart';

import '../config/app_config.dart';
import '../storage/session_store.dart';
import 'api_envelope.dart';
import 'api_exception.dart';
import 'certificate_pinning.dart';
import 'error_messages.dart';
import 'interceptors.dart';
import 'paginated.dart';
import 'json.dart';
import 'proxy_detection.dart';

class ApiResponse<T> {
  const ApiResponse(this.data, this.message);

  final T data;
  final String message;
}

class ApiClient {
  ApiClient({
    required String baseUrl,
    required SessionStore store,
    required SessionExpiredCallback onSessionExpired,
    HttpClientAdapter? adapter,
    DateTime Function()? clock,
    PinningConfig pinning = PinningConfig.disabled,
    ProxyDetector proxyDetector = const SystemProxyDetector(),
  }) : _store = store {
    BaseOptions options() => BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: AppConfig.connectTimeout,
      receiveTimeout: AppConfig.receiveTimeout,
      sendTimeout: AppConfig.sendTimeout,
      responseType: ResponseType.json,
      contentType: Headers.jsonContentType,
    );
    _dio = Dio(options());
    final refreshDio = Dio(options());
    // A test adapter wins; otherwise the (optionally pinned) dart:io adapter.
    final transport = adapter ?? createHttpClientAdapter(pinning);
    _dio.httpClientAdapter = transport;
    refreshDio.httpClientAdapter = transport;
    final secureTransport = SecureTransportInterceptor(config: pinning, detector: proxyDetector);
    refreshDio.interceptors
      ..add(secureTransport)
      ..add(DeviceHeadersInterceptor(store));
    auth = AuthInterceptor(
      dio: _dio,
      refreshDio: refreshDio,
      store: store,
      onSessionExpired: onSessionExpired,
      clock: clock,
    );
    _dio.interceptors
      ..add(secureTransport)
      ..add(DeviceHeadersInterceptor(store))
      ..add(auth);
  }

  late final Dio _dio;
  late final AuthInterceptor auth;
  final SessionStore _store;

  SessionStore get store => _store;

  Future<ApiResponse<T>> get<T>(
    String path, {
    required T Function(Object? data) parse,
    Map<String, Object?>? query,
    CancelToken? cancelToken,
    bool authenticated = true,
  }) => _send('GET', path, parse: parse, query: query, cancelToken: cancelToken, authenticated: authenticated);

  Future<ApiResponse<T>> post<T>(
    String path, {
    required T Function(Object? data) parse,
    Object? body,
    String? idempotencyKey,
    CancelToken? cancelToken,
    bool authenticated = true,
  }) => _send(
    'POST',
    path,
    parse: parse,
    body: body ?? const <String, Object?>{},
    idempotencyKey: idempotencyKey,
    cancelToken: cancelToken,
    authenticated: authenticated,
  );

  Future<ApiResponse<T>> patch<T>(String path, {required T Function(Object? data) parse, Object? body}) =>
      _send('PATCH', path, parse: parse, body: body);

  Future<ApiResponse<T>> put<T>(String path, {required T Function(Object? data) parse, Object? body}) =>
      _send('PUT', path, parse: parse, body: body);

  Future<ApiResponse<T>> delete<T>(String path, {required T Function(Object? data) parse, Object? body}) =>
      _send('DELETE', path, parse: parse, body: body);

  Future<Paginated<T>> page<T>(
    String path, {
    required T Function(JsonMap json) item,
    required int page,
    int perPage = 20,
    Map<String, Object?>? query,
    CancelToken? cancelToken,
  }) async {
    final res = await get(
      path,
      query: {...?query, 'page': page, 'per_page': perPage},
      cancelToken: cancelToken,
      parse: (data) => Paginated.fromJson(data, item),
    );
    return res.data;
  }

  Future<ApiResponse<T>> upload<T>(
    String path, {
    required File file,
    required Map<String, String> fields,
    required T Function(Object? data) parse,
    CancelToken? cancelToken,
  }) async {
    final name = file.path.split(Platform.pathSeparator).last;
    final form = FormData.fromMap({...fields, 'file': await MultipartFile.fromFile(file.path, filename: name)});
    return _send(
      'POST',
      path,
      parse: parse,
      body: form,
      cancelToken: cancelToken,
      contentType: Headers.multipartFormDataContentType,
    );
  }

  Future<ApiResponse<T>> _send<T>(
    String method,
    String path, {
    required T Function(Object? data) parse,
    Object? body,
    Map<String, Object?>? query,
    String? idempotencyKey,
    CancelToken? cancelToken,
    bool authenticated = true,
    String? contentType,
  }) async {
    if (!AppConfig.isConfigured && _dio.options.baseUrl.isEmpty) {
      throw const ApiException(kind: ApiErrorKind.http, message: ErrorMessages.notConfigured);
    }
    try {
      final res = await _dio.request<Object?>(
        path,
        data: body,
        queryParameters: query == null ? null : _cleanQuery(query),
        cancelToken: cancelToken,
        options: Options(
          method: method,
          contentType: contentType,
          extra: {RequestFlags.auth: authenticated, RequestFlags.idempotencyKey: ?idempotencyKey},
        ),
      );
      final envelope = ApiEnvelope.fromJson(res.data);
      if (!envelope.success) throw envelope.toException(statusCode: res.statusCode);
      try {
        return ApiResponse(parse(envelope.data), envelope.message);
      } on ApiException {
        rethrow;
      } catch (_) {
        throw ApiException.parse();
      }
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  static Map<String, Object?> _cleanQuery(Map<String, Object?> query) {
    final out = <String, Object?>{};
    query.forEach((key, value) {
      if (value == null) return;
      if (value is String && value.isEmpty) return;
      out[key] = value is bool ? (value ? 'true' : 'false') : value;
    });
    return out;
  }
}

ApiException mapDioException(DioException e) {
  final inner = e.error;
  if (inner is ApiException) return inner;
  if (inner is CertificatePinningException || inner is HandshakeException) {
    return const ApiException(kind: ApiErrorKind.network, message: ErrorMessages.insecureConnection);
  }
  switch (e.type) {
    case DioExceptionType.cancel:
      return ApiException.cancelled();
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.transformTimeout:
      return ApiException.timeout();
    case DioExceptionType.connectionError:
      return ApiException.network();
    case DioExceptionType.badCertificate:
      return const ApiException(kind: ApiErrorKind.network, message: ErrorMessages.insecureConnection);
    case DioExceptionType.badResponse:
    case DioExceptionType.unknown:
      final res = e.response;
      if (res == null) return ApiException.network();
      final retryAfter = int.tryParse(res.headers.value('retry-after') ?? '');
      try {
        return ApiEnvelope.fromJson(res.data).toException(
          statusCode: res.statusCode,
          retryAfter: retryAfter == null ? null : Duration(seconds: retryAfter),
        );
      } on ApiException {
        final status = res.statusCode;
        return ApiException(
          kind: status != null && status >= 500 ? ApiErrorKind.server : ApiErrorKind.http,
          message: ErrorMessages.forStatus(status),
          statusCode: status,
        );
      }
  }
}
