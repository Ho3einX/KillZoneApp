import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';

import '../config/app_config.dart';

/// TLS public-key (SPKI) pinning for the API host.
///
/// Pinning is OFF unless the build supplies both `PINNING_ENABLED=true` and at
/// least one valid pin in `API_PINS`. With no usable pin the client falls back
/// to the platform's normal certificate validation, so a build without a pin
/// keeps working exactly as before. See docs/SECURITY.md for how to add the
/// production pin.
///
/// When pinning is active, a connection to a pinned host must pass BOTH checks:
///  1. the normal chain + hostname validation against the system trust store,
///  2. the SHA-256 of the leaf certificate's SubjectPublicKeyInfo must be one
///     of the configured pins.
/// The pin is checked right after the TLS handshake and before any request
/// bytes (headers, tokens, body) are written to the socket.
class PinningConfig {
  const PinningConfig({required this.enabled, this.pins = const {}, this.hosts = const {}, this.blockProxy = true});

  /// Reads `PINNING_ENABLED`, `API_PINS`, `API_PINNED_HOSTS` and `BLOCK_PROXY`
  /// from `--dart-define` (via [AppConfig]).
  factory PinningConfig.fromEnvironment() => PinningConfig.parse(
    enabled: AppConfig.pinningEnabled,
    pins: AppConfig.apiPins,
    hosts: AppConfig.pinnedHosts,
    baseUrl: AppConfig.normalizedBaseUrl,
    blockProxy: AppConfig.blockProxy,
  );

  /// Builds a config from raw define values.
  ///
  /// [pins] is a comma/space separated list of base64 SHA-256 SPKI hashes, each
  /// optionally prefixed with `sha256/` (the OkHttp / HPKP notation).
  /// [hosts] is a comma separated host list; when empty, the host of [baseUrl]
  /// is pinned. Malformed pins are ignored; if none are left, pinning stays off.
  factory PinningConfig.parse({
    required bool enabled,
    required String pins,
    required String hosts,
    required String baseUrl,
    bool blockProxy = true,
  }) {
    final parsedPins = <String>{};
    for (final raw in pins.split(RegExp(r'[,\s]+'))) {
      final pin = normalizePin(raw);
      if (pin != null) {
        parsedPins.add(pin);
      } else if (raw.trim().isNotEmpty) {
        developer.log('Ignoring malformed API pin (expected base64 SHA-256).', name: 'kz.pinning');
      }
    }
    final parsedHosts = <String>{
      for (final h in hosts.split(RegExp(r'[,\s]+')))
        if (h.trim().isNotEmpty) h.trim().toLowerCase(),
    };
    if (parsedHosts.isEmpty) {
      final host = Uri.tryParse(baseUrl)?.host ?? '';
      if (host.isNotEmpty) parsedHosts.add(host.toLowerCase());
    }
    if (enabled && parsedPins.isEmpty) {
      developer.log('PINNING_ENABLED is set but API_PINS has no valid pin; pinning is OFF.', name: 'kz.pinning');
    }
    return PinningConfig(enabled: enabled, pins: parsedPins, hosts: parsedHosts, blockProxy: blockProxy);
  }

  static const disabled = PinningConfig(enabled: false);

  final bool enabled;

  /// Base64 SHA-256 hashes of accepted SubjectPublicKeyInfo blocks.
  final Set<String> pins;

  /// Lower-case host names the pins apply to.
  final Set<String> hosts;

  /// Refuse to talk to a pinned host while a proxy is configured.
  final bool blockProxy;

  /// True only when pinning is switched on AND there is something to pin to.
  bool get isActive => enabled && pins.isNotEmpty && hosts.isNotEmpty;

  bool get shouldBlockProxy => isActive && blockProxy;

  bool coversHost(String host) => isActive && hosts.contains(host.toLowerCase());

  /// Accepts `sha256/<base64>` or `<base64>`; returns the bare base64 when it
  /// decodes to exactly 32 bytes, otherwise null.
  static String? normalizePin(String raw) {
    var value = raw.trim();
    if (value.isEmpty) return null;
    if (value.toLowerCase().startsWith('sha256/')) value = value.substring(7);
    try {
      final bytes = base64.decode(base64.normalize(value));
      if (bytes.length != 32) return null;
      return base64.encode(bytes);
    } on FormatException {
      return null;
    }
  }
}

/// Thrown when a pinned host presents a key that matches none of the pins, or
/// when a pinned host is reached without TLS.
class CertificatePinningException implements IOException {
  const CertificatePinningException(this.host, this.reason);

  final String host;
  final String reason;

  @override
  String toString() => 'CertificatePinningException($host: $reason)';
}

/// Returns the base64 SHA-256 of the SubjectPublicKeyInfo inside an X.509
/// certificate, or null when [certificateDer] is not a parsable certificate.
String? spkiPinOf(Uint8List certificateDer) {
  final spki = extractSubjectPublicKeyInfo(certificateDer);
  if (spki == null) return null;
  return base64.encode(sha256.convert(spki).bytes);
}

/// Extracts the DER-encoded SubjectPublicKeyInfo (tag + length + value) from a
/// DER X.509 certificate:
/// `Certificate ::= SEQUENCE { tbsCertificate SEQUENCE { [0] version OPTIONAL,
/// serialNumber, signature, issuer, validity, subject, subjectPublicKeyInfo, ...}}`
Uint8List? extractSubjectPublicKeyInfo(Uint8List der) {
  try {
    final cert = _Tlv.read(der, 0);
    if (cert.tag != 0x30) return null;
    final tbs = _Tlv.read(der, cert.valueStart);
    if (tbs.tag != 0x30) return null;
    final children = <_Tlv>[];
    var offset = tbs.valueStart;
    while (offset < tbs.end && children.length < 8) {
      final child = _Tlv.read(der, offset);
      children.add(child);
      offset = child.end;
    }
    final first = children.isNotEmpty && children.first.tag == 0xA0 ? 1 : 0;
    final index = first + 5;
    if (children.length <= index) return null;
    final spki = children[index];
    if (spki.tag != 0x30) return null;
    return Uint8List.sublistView(der, spki.start, spki.end);
  } on RangeError {
    return null;
  } on FormatException {
    return null;
  }
}

class _Tlv {
  const _Tlv(this.tag, this.start, this.valueStart, this.end);

  final int tag;
  final int start;
  final int valueStart;
  final int end;

  static _Tlv read(Uint8List data, int offset) {
    final tag = data[offset];
    var cursor = offset + 1;
    final first = data[cursor++];
    int length;
    if (first < 0x80) {
      length = first;
    } else {
      final count = first & 0x7F;
      if (count == 0 || count > 4) throw const FormatException('unsupported DER length');
      length = 0;
      for (var i = 0; i < count; i++) {
        length = (length << 8) | data[cursor++];
      }
    }
    final end = cursor + length;
    if (end > data.length) throw const FormatException('truncated DER');
    return _Tlv(tag, offset, cursor, end);
  }
}

/// Decides whether a peer certificate is acceptable for [host].
class CertificatePinner {
  const CertificatePinner(this.config);

  final PinningConfig config;

  /// True when [host] is not pinned, or the leaf key matches a configured pin.
  bool accepts(Uint8List? certificateDer, String host) {
    if (!config.coversHost(host)) return true;
    if (certificateDer == null) return false;
    final pin = spkiPinOf(certificateDer);
    return pin != null && config.pins.contains(pin);
  }

  /// `badCertificateCallback` used while pinning is active. It is only reached
  /// when the platform has ALREADY rejected the chain (untrusted issuer,
  /// expired, wrong host). A pinned host is never allowed to bypass the chain
  /// check, so this rejects every such certificate; for a pinned host it also
  /// records whether the key matched, which helps when rotating keys.
  bool badCertificateCallback(X509Certificate cert, String host, int port) {
    if (config.coversHost(host)) {
      final matched = accepts(cert.der, host);
      developer.log(
        'Rejected untrusted certificate for pinned host $host (pin ${matched ? 'matched' : 'mismatch'}).',
        name: 'kz.pinning',
      );
    }
    return false;
  }

  /// Installs pinning on [client]: connections to pinned hosts are opened by
  /// this pinner, never through a proxy, and are dropped before any request
  /// data is sent when the key does not match. Other hosts keep the client's
  /// normal behaviour (proxy from environment, platform validation).
  void configure(HttpClient client, {SecurityContext? context}) {
    if (!config.isActive) return;
    client.badCertificateCallback = badCertificateCallback;
    client.findProxy = (uri) => config.coversHost(uri.host) ? 'DIRECT' : HttpClient.findProxyFromEnvironment(uri);
    client.connectionFactory = (uri, proxyHost, proxyPort) {
      final host = uri.host;
      final secure = uri.isScheme('https') || uri.isScheme('wss');
      if (!config.coversHost(host)) {
        if (proxyHost != null && proxyPort != null) return Socket.startConnect(proxyHost, proxyPort);
        if (secure) {
          return SecureSocket.startConnect(host, uri.port, context: context);
        }
        return Socket.startConnect(host, uri.port);
      }
      if (!secure) {
        return Future.error(CertificatePinningException(host, 'pinned host must use https'));
      }
      return SecureSocket.startConnect(
        host,
        uri.port,
        context: context,
        onBadCertificate: (cert) => badCertificateCallback(cert, host, uri.port),
      ).then((task) {
        final verified = task.socket.then<SecureSocket>((socket) {
          if (accepts(socket.peerCertificate?.der, host)) return socket;
          socket.destroy();
          throw CertificatePinningException(host, 'certificate public key does not match any pin');
        });
        return ConnectionTask.fromSocket(verified, task.cancel);
      });
    };
  }
}

/// The adapter every [Dio] in [ApiClient] uses. Returns a plain
/// [IOHttpClientAdapter] when pinning is off, so nothing changes for builds
/// without a pin. [context] is only for tests (custom trust roots).
HttpClientAdapter createHttpClientAdapter(PinningConfig config, {SecurityContext? context}) {
  if (!config.isActive) return IOHttpClientAdapter();
  final pinner = CertificatePinner(config);
  return IOHttpClientAdapter(
    createHttpClient: () {
      final client = HttpClient(context: context);
      pinner.configure(client, context: context);
      return client;
    },
    // Second line of defence: re-check the leaf on every response.
    validateCertificate: (cert, host, port) => pinner.accepts(cert?.der, host),
  );
}

/// Applies the same pinning to every `dart:io` [HttpClient] the app creates
/// (network images, file downloads), not just the API client. Installed from
/// `main()` only when pinning is active.
class PinningHttpOverrides extends HttpOverrides {
  PinningHttpOverrides(this.config);

  final PinningConfig config;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    CertificatePinner(config).configure(client, context: context);
    return client;
  }
}
