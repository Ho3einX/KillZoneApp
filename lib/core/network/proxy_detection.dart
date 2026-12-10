import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';

import 'api_exception.dart';
import 'certificate_pinning.dart';
import 'error_messages.dart';

/// Finds out whether traffic to a URL would go through a proxy (a common way
/// to intercept and read app traffic).
abstract interface class ProxyDetector {
  /// Returns a description of the proxy in use for [uri], or null when the
  /// connection is direct.
  Future<String?> detect(Uri uri);
}

/// Checks the `http_proxy`/`https_proxy` environment (what `dart:io` itself
/// would use) and, on Android, the system/Wi-Fi proxy through the
/// `ir.killzone/network_security` channel implemented in MainActivity.
/// Platforms without the channel (iOS today) only get the environment check.
class SystemProxyDetector implements ProxyDetector {
  const SystemProxyDetector({this.environment, this.channel = const MethodChannel(channelName)});

  static const channelName = 'ir.killzone/network_security';

  final Map<String, String>? environment;
  final MethodChannel? channel;

  @override
  Future<String?> detect(Uri uri) async {
    final fromEnv = HttpClient.findProxyFromEnvironment(uri, environment: environment);
    if (fromEnv.trim().toUpperCase() != 'DIRECT') return fromEnv;
    final ch = channel;
    if (ch == null) return null;
    try {
      final system = await ch.invokeMethod<String>('systemProxy', {'url': uri.toString()});
      return system == null || system.trim().isEmpty ? null : system;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } catch (_) {
      // No binding (tests, background isolate): treat as no proxy.
      return null;
    }
  }
}

/// A detector with a fixed answer, for tests and for builds that want the
/// check off entirely.
class StaticProxyDetector implements ProxyDetector {
  const StaticProxyDetector([this.proxy]);

  final String? proxy;

  @override
  Future<String?> detect(Uri uri) async => proxy;
}

/// Fails requests to a pinned host while a proxy is configured, so an
/// interception setup surfaces as a clear Persian error instead of a silent
/// downgrade. Does nothing unless pinning is active and `BLOCK_PROXY` is on,
/// which keeps debugging through Charles/mitmproxy possible in dev builds.
class SecureTransportInterceptor extends Interceptor {
  SecureTransportInterceptor({required this.config, required this.detector});

  final PinningConfig config;
  final ProxyDetector detector;

  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    if (!config.shouldBlockProxy) return handler.next(options);
    final uri = options.uri;
    if (!config.coversHost(uri.host)) return handler.next(options);
    final proxy = await detector.detect(uri);
    if (proxy == null) return handler.next(options);
    handler.reject(
      DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
        error: const ApiException(kind: ApiErrorKind.network, message: ErrorMessages.proxyDetected),
        message: 'Proxy detected for pinned host',
      ),
    );
  }
}
