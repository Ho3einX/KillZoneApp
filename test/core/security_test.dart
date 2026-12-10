import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:killzone/core/network/api_client.dart';
import 'package:killzone/core/network/api_exception.dart';
import 'package:killzone/core/network/certificate_pinning.dart';
import 'package:killzone/core/network/error_messages.dart';
import 'package:killzone/core/network/json.dart';
import 'package:killzone/core/network/proxy_detection.dart';
import 'package:killzone/core/storage/encrypted_cache.dart';
import 'package:killzone/core/storage/session_store.dart';

import '../support/fake_adapter.dart';

// Throwaway self-signed certificate + key for 127.0.0.1/localhost, used only
// by these tests. Not a production credential.
const _testCertPem = """
-----BEGIN CERTIFICATE-----
MIIBmzCCAUGgAwIBAgIUPgpoYcvdrK9jueBGTnFX+hVtKuMwCgYIKoZIzj0EAwIw
FDESMBAGA1UEAwwJbG9jYWxob3N0MCAXDTI2MTIxMDE5NDUyMFoYDzIxMjYxMTE2
MTk0NTIwWjAUMRIwEAYDVQQDDAlsb2NhbGhvc3QwWTATBgcqhkjOPQIBBggqhkjO
PQMBBwNCAAQuRkYE+ua0+uWAmpxI1xJ2Ox2mNFU+c6ubuOSu7IgkKL1qdC+g8QDO
5fEPqp3l/l/K0QlXqrUkUVVmhnz4P5z6o28wbTAdBgNVHQ4EFgQUQtj2T605YO8Z
a1wLKiaiy1RvJOMwHwYDVR0jBBgwFoAUQtj2T605YO8Za1wLKiaiy1RvJOMwGgYD
VR0RBBMwEYIJbG9jYWxob3N0hwR/AAABMA8GA1UdEwEB/wQFMAMBAf8wCgYIKoZI
zj0EAwIDSAAwRQIgNyY+UvfQiXtX+ubCjIX5WcPGB49lYUM1Fy5BOsvWEawCIQDv
MgLsArbPNvdhG7hIurTzAJPo17ZTnU1nxFtjexgj+A==
-----END CERTIFICATE-----
""";

const _testKeyPem = """
-----BEGIN PRIVATE KEY-----
MIGHAgEAMBMGByqGSM49AgEGCCqGSM49AwEHBG0wawIBAQQgOkrHYxeGYBPTsAI6
soIq3jhdMfjptYgQDoSJlidtoEyhRANCAAQuRkYE+ua0+uWAmpxI1xJ2Ox2mNFU+
c6ubuOSu7IgkKL1qdC+g8QDO5fEPqp3l/l/K0QlXqrUkUVVmhnz4P5z6
-----END PRIVATE KEY-----
""";

/// `openssl x509 -pubkey -noout | openssl pkey -pubin -outform der | openssl dgst -sha256 -binary | base64`
const _testPin = 'lEEMPcKIg2/ZGPxkSkoCqL+s2apr/deVoX/Lv347+7U=';

/// SPKI pin of an unrelated key: what an interception proxy would present.
const _otherPin = '+aalVjNGa4lzeV7uPDh+3T0FXoQyaXNfYj9F+pbm5gk=';

Uint8List _pemToDer(String pem) {
  final body = pem.split('\n').where((l) => l.isNotEmpty && !l.startsWith('-----')).join();
  return base64.decode(body);
}

ApiClient _client(
  String baseUrl, {
  required PinningConfig pinning,
  ProxyDetector? detector,
  HttpClientAdapter? adapter,
}) => ApiClient(
  baseUrl: baseUrl,
  store: MemorySessionStore(),
  onSessionExpired: (_) {},
  adapter: adapter,
  pinning: pinning,
  proxyDetector: detector ?? const StaticProxyDetector(),
);

Future<Object?> _ping(ApiClient api) async =>
    (await api.get('/ping', authenticated: false, parse: (d) => asMap(d)['pong'])).data;

void main() {
  group('PinningConfig', () {
    test('is off by default (no dart-define supplied)', () {
      final config = PinningConfig.fromEnvironment();
      expect(config.enabled, isFalse);
      expect(config.isActive, isFalse);
      expect(config.shouldBlockProxy, isFalse);
    });

    test('enabled without a usable pin falls through to normal validation', () {
      final config = PinningConfig.parse(
        enabled: true,
        pins: 'not-a-pin, sha256/abc',
        hosts: '',
        baseUrl: 'https://api.killzone.ir/api/v1',
      );
      expect(config.pins, isEmpty);
      expect(config.isActive, isFalse);
      expect(config.coversHost('api.killzone.ir'), isFalse);
    });

    test('parses sha256/ pins and defaults the host to API_BASE_URL', () {
      final config = PinningConfig.parse(
        enabled: true,
        pins: 'sha256/$_testPin, $_otherPin',
        hosts: '',
        baseUrl: 'https://API.killzone.ir/api/v1',
      );
      expect(config.pins, {_testPin, _otherPin});
      expect(config.hosts, {'api.killzone.ir'});
      expect(config.isActive, isTrue);
      expect(config.coversHost('api.killzone.ir'), isTrue);
      expect(config.coversHost('cdn.example.com'), isFalse);
    });

    test('computes the SPKI pin of a DER certificate', () {
      expect(spkiPinOf(_pemToDer(_testCertPem)), _testPin);
      expect(spkiPinOf(Uint8List.fromList([1, 2, 3])), isNull);
    });

    test('pinner rejects a mismatching key and ignores unpinned hosts', () {
      final der = _pemToDer(_testCertPem);
      const pinner = CertificatePinner(PinningConfig(enabled: true, pins: {_otherPin}, hosts: {'api.killzone.ir'}));
      expect(pinner.accepts(der, 'api.killzone.ir'), isFalse);
      expect(pinner.accepts(null, 'api.killzone.ir'), isFalse);
      expect(pinner.accepts(der, 'cdn.example.com'), isTrue);
      const matching = CertificatePinner(PinningConfig(enabled: true, pins: {_testPin}, hosts: {'api.killzone.ir'}));
      expect(matching.accepts(der, 'api.killzone.ir'), isTrue);
    });
  });

  group('TLS pinning against a real TLS server', () {
    late HttpServer server;
    late String baseUrl;
    late SecurityContext trusting;
    var hits = 0;

    setUpAll(() async {
      final serverContext = SecurityContext()
        ..useCertificateChainBytes(utf8.encode(_testCertPem))
        ..usePrivateKeyBytes(utf8.encode(_testKeyPem));
      server = await HttpServer.bindSecure(InternetAddress.loopbackIPv4, 0, serverContext);
      server.listen((request) async {
        hits++;
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode(ok({'pong': true})));
        await request.response.close();
      });
      baseUrl = 'https://127.0.0.1:${server.port}/api/v1';
      // Stand-in for the system trust store: trusts the test certificate.
      trusting = SecurityContext(withTrustedRoots: false)..setTrustedCertificatesBytes(utf8.encode(_testCertPem));
    });

    tearDownAll(() => server.close(force: true));

    PinningConfig pinned(String pin) => PinningConfig(enabled: true, pins: {pin}, hosts: const {'127.0.0.1'});

    test('matching pin: request succeeds', () async {
      final config = pinned(_testPin);
      final api = _client(
        baseUrl,
        pinning: config,
        adapter: createHttpClientAdapter(config, context: trusting),
      );
      final before = hits;
      expect(await _ping(api), isTrue);
      expect(hits, before + 1);
    });

    test('pin mismatch: rejected before the request is sent', () async {
      final config = pinned(_otherPin);
      final api = _client(
        baseUrl,
        pinning: config,
        adapter: createHttpClientAdapter(config, context: trusting),
      );
      final before = hits;
      await expectLater(
        _ping(api),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', ErrorMessages.insecureConnection)),
      );
      expect(hits, before, reason: 'no request bytes may reach a host whose key does not match');
    });

    test('pinned host over plain http is refused', () async {
      const config = PinningConfig(enabled: true, pins: {_testPin}, hosts: {'127.0.0.1'});
      final api = _client(
        'http://127.0.0.1:${server.port}/api/v1',
        pinning: config,
        adapter: createHttpClientAdapter(config, context: trusting),
      );
      await expectLater(
        _ping(api),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', ErrorMessages.insecureConnection)),
      );
    });

    test('pinning disabled: an untrusted certificate is still rejected by normal validation', () async {
      final api = _client(
        baseUrl,
        pinning: PinningConfig.disabled,
        adapter: createHttpClientAdapter(PinningConfig.disabled),
      );
      await expectLater(
        _ping(api),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', ErrorMessages.insecureConnection)),
      );
    });
  });

  group('Pinning off / proxy detection', () {
    const pinnedFake = PinningConfig(enabled: true, pins: {_testPin}, hosts: {'killzone.test'});

    test('pinning disabled: normal request succeeds against the fake adapter, even with a proxy set', () async {
      final adapter = FakeAdapter((_) => jsonBody(200, ok({'pong': true})));
      final api = _client(
        'http://killzone.test/api/v1',
        pinning: PinningConfig.disabled,
        detector: const StaticProxyDetector('PROXY 10.0.0.2:8888'),
        adapter: adapter,
      );
      expect(await _ping(api), isTrue);
      expect(adapter.requests, hasLength(1));
    });

    test('pinning enabled + proxy detected: request fails with the Persian proxy error', () async {
      final adapter = FakeAdapter((_) => jsonBody(200, ok({'pong': true})));
      final api = _client(
        'http://killzone.test/api/v1',
        pinning: pinnedFake,
        detector: const StaticProxyDetector('PROXY 10.0.0.2:8888'),
        adapter: adapter,
      );
      await expectLater(
        _ping(api),
        throwsA(
          isA<ApiException>()
              .having((e) => e.message, 'message', ErrorMessages.proxyDetected)
              .having((e) => e.kind, 'kind', ApiErrorKind.network),
        ),
      );
      expect(adapter.requests, isEmpty);
    });

    test('pinning enabled, no proxy: request goes through', () async {
      final adapter = FakeAdapter((_) => jsonBody(200, ok({'pong': true})));
      final api = _client('http://killzone.test/api/v1', pinning: pinnedFake, adapter: adapter);
      expect(await _ping(api), isTrue);
    });

    test('BLOCK_PROXY=false keeps proxy debugging possible while pinned', () async {
      final adapter = FakeAdapter((_) => jsonBody(200, ok({'pong': true})));
      final api = _client(
        'http://killzone.test/api/v1',
        pinning: const PinningConfig(enabled: true, pins: {_testPin}, hosts: {'killzone.test'}, blockProxy: false),
        detector: const StaticProxyDetector('PROXY 10.0.0.2:8888'),
        adapter: adapter,
      );
      expect(await _ping(api), isTrue);
    });

    test('SystemProxyDetector reads the proxy environment', () async {
      final uri = Uri.parse('https://api.killzone.ir/api/v1/ping');
      expect(
        await const SystemProxyDetector(environment: {'https_proxy': 'mitm.local:8080'}, channel: null).detect(uri),
        contains('mitm.local:8080'),
      );
      expect(await const SystemProxyDetector(environment: {}, channel: null).detect(uri), isNull);
    });
  });

  group('Encrypted on-device storage', () {
    test('EncryptedCache round-trips a token and never stores it in clear', () async {
      final data = MemoryKeyValueBackend();
      final keys = MemoryKeyValueBackend();
      const token = 'eyJhbGciOiJIUzI1NiJ9.refresh-token-secret';
      await EncryptedCache(data: data, keyStore: keys).write('kz.cached_refresh', token);

      expect(keys.values['kz.cache_key.v1'], isNotNull);
      final stored = data.values['kz.cached_refresh']!;
      expect(stored, isNot(contains(token)));
      expect(stored, isNot(contains('refresh-token-secret')));

      // A new instance (app restart) reads it with the key from secure storage.
      expect(await EncryptedCache(data: data, keyStore: keys).read('kz.cached_refresh'), token);
    });

    test('EncryptedCache rejects tampered or moved ciphertext', () async {
      final data = MemoryKeyValueBackend();
      final cache = EncryptedCache(data: data, keyStore: MemoryKeyValueBackend());
      await cache.writeJson('kz.profile', {'phone': '09120000000', 'balance': 45000});
      expect(await cache.readJson('kz.profile'), {'phone': '09120000000', 'balance': 45000});

      data.values['kz.other'] = data.values['kz.profile']!;
      expect(await cache.read('kz.other'), isNull, reason: 'ciphertext is bound to its slot');

      final sealed = data.values['kz.profile']!;
      final bytes = base64.decode(sealed.substring(5));
      bytes[bytes.length - 1] ^= 0x01;
      data.values['kz.profile'] = 'kzc1:${base64.encode(bytes)}';
      expect(await cache.read('kz.profile'), isNull);
      expect(data.values.containsKey('kz.profile'), isFalse);

      data.values['kz.plain'] = '{"phone":"0912"}';
      expect(await cache.read('kz.plain'), isNull, reason: 'plaintext is never returned');
    });

    test('SecureSessionStore round-trips tokens through secure storage', () async {
      FlutterSecureStorage.setMockInitialValues({});
      final expires = DateTime.utc(2026, 12, 10, 20);
      final store = SecureSessionStore();
      await store.writeTokens(
        AuthTokens(accessToken: 'access-1', refreshToken: 'refresh-1', sessionId: 's1', accessExpiresAt: expires),
      );
      final reread = await SecureSessionStore().readTokens();
      expect(reread?.accessToken, 'access-1');
      expect(reread?.refreshToken, 'refresh-1');
      expect(reread?.sessionId, 's1');
      expect(reread?.accessExpiresAt, expires);
      await store.clearTokens();
      expect(await SecureSessionStore().readTokens(), isNull);
    });
  });
}
