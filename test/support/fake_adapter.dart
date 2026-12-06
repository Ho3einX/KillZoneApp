import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'package:killzone/core/storage/session_store.dart';

typedef FakeHandler = ResponseBody Function(RequestOptions options);

class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.handler);

  final FakeHandler handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}

  int count(String path) => requests.where((r) => r.path == path).length;
}

ResponseBody jsonBody(int status, Map<String, Object?> body, {Map<String, List<String>> headers = const {}}) =>
    ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
        ...headers,
      },
    );

Map<String, Object?> ok(Object? data, {String message = 'ok'}) => {
  'success': true,
  'message': message,
  'data': data,
  'errors': null,
  'code': null,
  'request_id': 'req-1',
};

Map<String, Object?> failure(String code, String message, {Map<String, Object?>? errors}) => {
  'success': false,
  'message': message,
  'data': null,
  'errors': errors,
  'code': code,
  'request_id': 'req-2',
};

class MemorySessionStore implements SessionStore {
  MemorySessionStore([this.tokens]);

  AuthTokens? tokens;

  @override
  Future<void> clearTokens() async => tokens = null;

  @override
  Future<String> deviceId() async => 'device-test-id';

  @override
  Future<AuthTokens?> readTokens() async => tokens;

  @override
  Future<void> writeTokens(AuthTokens tokens) async => this.tokens = tokens;
}
