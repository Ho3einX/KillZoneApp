import 'package:flutter_test/flutter_test.dart';
import 'package:killzone/core/network/api_client.dart';
import 'package:killzone/core/network/api_envelope.dart';
import 'package:killzone/core/network/api_exception.dart';
import 'package:killzone/core/network/json.dart';
import 'package:killzone/core/storage/session_store.dart';

import '../support/fake_adapter.dart';

AuthTokens _tokens(String access, String refresh, {DateTime? expires}) =>
    AuthTokens(accessToken: access, refreshToken: refresh, sessionId: 's1', accessExpiresAt: expires);

Map<String, Object?> _tokenJson(String access, String refresh) => {
  'tokens': {
    'access_token': access,
    'token_type': 'Bearer',
    'expires_in': 900,
    'access_expires_at': DateTime.now().toUtc().add(const Duration(minutes: 15)).toIso8601String(),
    'refresh_token': refresh,
    'session_id': 's1',
  },
};

void main() {
  group('ApiEnvelope', () {
    test('parses a success envelope', () {
      final env = ApiEnvelope.fromJson(ok({'available': 45000}, message: 'موجودی کیف پول دریافت شد.'));
      expect(env.success, isTrue);
      expect(env.message, 'موجودی کیف پول دریافت شد.');
      expect(asMap(env.data)['available'], 45000);
      expect(env.requestId, 'req-1');
    });

    test('maps validation errors to field errors', () {
      final env = ApiEnvelope.fromJson(
        failure(
          'validation_failed',
          'اطلاعات ارسال‌شده معتبر نیست.',
          errors: {
            'email': ['ایمیل معتبر نیست.'],
            'code': 'کد نادرست است.',
          },
        ),
      );
      final e = env.toException(statusCode: 422);
      expect(e.kind, ApiErrorKind.validation);
      expect(e.fieldError('email'), 'ایمیل معتبر نیست.');
      expect(e.fieldError('code'), 'کد نادرست است.');
      expect(e.code, 'validation_failed');
    });

    test('classifies status codes', () {
      expect(
        ApiEnvelope.fromJson(failure('rate_limited', 'x')).toException(statusCode: 429).kind,
        ApiErrorKind.rateLimited,
      );
      expect(
        ApiEnvelope.fromJson(failure('maintenance', 'x')).toException(statusCode: 503).kind,
        ApiErrorKind.maintenance,
      );
      expect(
        ApiEnvelope.fromJson(failure('internal_error', 'x')).toException(statusCode: 500).kind,
        ApiErrorKind.server,
      );
      expect(
        ApiEnvelope.fromJson(failure('token_expired', 'x')).toException(statusCode: 401).kind,
        ApiErrorKind.unauthorized,
      );
    });

    test('rejects a body that is not an envelope', () {
      expect(() => ApiEnvelope.fromJson({'foo': 1}), throwsA(isA<ApiException>()));
      expect(() => ApiEnvelope.fromJson('<html>'), throwsA(isA<ApiException>()));
    });
  });

  group('ApiClient', () {
    late MemorySessionStore store;
    late List<ApiException> expired;

    ApiClient build(FakeAdapter adapter) =>
        ApiClient(baseUrl: 'https://api.test/api/v1', store: store, adapter: adapter, onSessionExpired: expired.add);

    setUp(() {
      store = MemorySessionStore(_tokens('a1', 'r1'));
      expired = [];
    });

    test('sends bearer, device id and idempotency headers', () async {
      final adapter = FakeAdapter((o) => jsonBody(201, ok({'status': 'registered'})));
      await build(adapter).post('/rooms/x/register', idempotencyKey: 'key-123456789', parse: (d) => d);
      final req = adapter.requests.single;
      expect(req.headers['Authorization'], 'Bearer a1');
      expect(req.headers['X-Device-Id'], 'device-test-id');
      expect(req.headers['Idempotency-Key'], 'key-123456789');
    });

    test('omits bearer on public endpoints', () async {
      final adapter = FakeAdapter((o) => jsonBody(200, ok({'resend_hint_seconds': 60})));
      await build(adapter)
          .post('/auth/otp/request', authenticated: false, body: {'email': 'a@gmail.com'}, parse: (d) => d);
      expect(adapter.requests.single.headers.containsKey('Authorization'), isFalse);
    });

    test('maps 422 responses into ApiException with Persian message', () async {
      final adapter = FakeAdapter(
        (o) => jsonBody(
          422,
          failure(
            'validation_failed',
            'اطلاعات ارسال‌شده معتبر نیست.',
            errors: {
              'phone': ['شماره نامعتبر'],
            },
          ),
        ),
      );
      await expectLater(
        build(adapter).patch('/me', body: {'phone': '1'}, parse: (d) => d),
        throwsA(isA<ApiException>().having((e) => e.fieldError('phone'), 'phone', 'شماره نامعتبر')),
      );
    });

    test('reads Retry-After on 429', () async {
      final adapter = FakeAdapter(
        (o) => jsonBody(
          429,
          failure('otp_cooldown', 'صبر کنید'),
          headers: {
            'retry-after': ['42'],
          },
        ),
      );
      await expectLater(
        build(adapter).post('/auth/otp/request', authenticated: false, parse: (d) => d),
        throwsA(isA<ApiException>().having((e) => e.retryAfter, 'retryAfter', const Duration(seconds: 42))),
      );
    });

    test('refreshes once on token_expired and replays the request', () async {
      final adapter = FakeAdapter((o) {
        if (o.path == '/auth/refresh') {
          expect((o.data as Map)['refresh_token'], 'r1');
          return jsonBody(200, ok(_tokenJson('a2', 'r2')));
        }
        return o.headers['Authorization'] == 'Bearer a2'
            ? jsonBody(200, ok({'id': 'u1'}))
            : jsonBody(401, failure('token_expired', 'توکن منقضی شده'));
      });
      final res = await build(adapter).get('/me', parse: (d) => asMap(d)['id']);
      expect(res.data, 'u1');
      expect(adapter.count('/auth/refresh'), 1);
      expect(store.tokens?.refreshToken, 'r2');
      expect(expired, isEmpty);
    });

    test('concurrent 401s share a single refresh (rotation-safe)', () async {
      var refreshCalls = 0;
      final adapter = FakeAdapter((o) {
        if (o.path == '/auth/refresh') {
          refreshCalls++;
          return jsonBody(200, ok(_tokenJson('a2', 'r2')));
        }
        return o.headers['Authorization'] == 'Bearer a2'
            ? jsonBody(200, ok({'path': o.path}))
            : jsonBody(401, failure('token_expired', 'x'));
      });
      final client = build(adapter);
      final futures = [
        client.get('/me', parse: (d) => d),
        client.get('/wallet', parse: (d) => d),
        client.get('/home', parse: (d) => d),
      ];
      await Future.wait(futures);
      expect(refreshCalls, 1);
    });

    test('reused refresh token clears the session and reports expiry', () async {
      final adapter = FakeAdapter((o) {
        if (o.path == '/auth/refresh') return jsonBody(401, failure('refresh_token_reused', 'استفاده مجدد'));
        return jsonBody(401, failure('token_expired', 'x'));
      });
      await expectLater(build(adapter).get('/me', parse: (d) => d), throwsA(isA<ApiException>()));
      expect(store.tokens, isNull);
      expect(expired.single.code, 'refresh_token_reused');
    });

    test('session_revoked logs out without trying to refresh', () async {
      final adapter = FakeAdapter((o) => jsonBody(401, failure('session_revoked', 'نشست پایان یافته')));
      await expectLater(
        build(adapter).get('/me', parse: (d) => d),
        throwsA(isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.unauthorized)),
      );
      expect(adapter.count('/auth/refresh'), 0);
      expect(store.tokens, isNull);
      expect(expired, hasLength(1));
    });

    test('refreshes proactively when the access token is about to expire', () async {
      store.tokens = _tokens('a1', 'r1', expires: DateTime.now().toUtc().add(const Duration(seconds: 5)));
      final adapter = FakeAdapter((o) {
        if (o.path == '/auth/refresh') return jsonBody(200, ok(_tokenJson('a2', 'r2')));
        return jsonBody(200, ok({'auth': o.headers['Authorization']}));
      });
      final res = await build(adapter).get('/wallet', parse: (d) => asMap(d)['auth']);
      expect(res.data, 'Bearer a2');
      expect(adapter.count('/auth/refresh'), 1);
    });

    test('a network failure during refresh keeps the session', () async {
      final adapter = FakeAdapter((o) {
        if (o.path == '/auth/refresh') throw Exception('socket closed');
        return jsonBody(401, failure('token_expired', 'x'));
      });
      await expectLater(build(adapter).get('/me', parse: (d) => d), throwsA(isA<ApiException>()));
      expect(store.tokens, isNotNull);
      expect(expired, isEmpty);
    });
  });
}
