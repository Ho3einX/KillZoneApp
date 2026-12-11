import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

/// Where deep links come from: the Android side (MainActivity, channels
/// `ir.killzone/deep_links` and `ir.killzone/deep_links/events`).
abstract interface class DeepLinkPlatform {
  /// The link the app was launched with, once; null when it was opened normally.
  Future<Uri?> initialLink();

  /// Links opened while the app is already running.
  Stream<Uri> get links;
}

DeepLinkPlatform defaultDeepLinkPlatform() =>
    Platform.isAndroid ? const MethodChannelDeepLinkPlatform() : const NoDeepLinkPlatform();

class MethodChannelDeepLinkPlatform implements DeepLinkPlatform {
  const MethodChannelDeepLinkPlatform([
    this._channel = const MethodChannel(channelName),
    this._events = const EventChannel(eventsName),
  ]);

  static const channelName = 'ir.killzone/deep_links';
  static const eventsName = 'ir.killzone/deep_links/events';

  final MethodChannel _channel;
  final EventChannel _events;

  @override
  Future<Uri?> initialLink() async {
    try {
      final link = await _channel.invokeMethod<String>('initialLink');
      return link == null ? null : Uri.tryParse(link);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Stream<Uri> get links => _events
      .receiveBroadcastStream()
      .handleError((Object _) {})
      .map((event) => event is String ? Uri.tryParse(event) : null)
      .where((uri) => uri != null)
      .cast<Uri>();
}

/// Platforms without deep links (tests, desktop).
class NoDeepLinkPlatform implements DeepLinkPlatform {
  const NoDeepLinkPlatform();

  @override
  Future<Uri?> initialLink() async => null;

  @override
  Stream<Uri> get links => const Stream.empty();
}
