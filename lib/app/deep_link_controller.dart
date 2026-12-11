import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/deeplink/deep_link_platform.dart';
import '../core/deeplink/deep_links.dart';
import 'router.dart';
import 'session.dart';

final deepLinkPlatformProvider = Provider<DeepLinkPlatform>((ref) => defaultDeepLinkPlatform());

/// Opens deep links. State is the location still waiting to open: a link that
/// arrives during boot, or before the player has signed in, is kept and opened
/// once they reach the app, on top of the home tab so Back returns to it.
final deepLinkControllerProvider = NotifierProvider<DeepLinkController, String?>(DeepLinkController.new);

class DeepLinkController extends Notifier<String?> {
  bool _flushScheduled = false;

  @override
  String? build() {
    final platform = ref.watch(deepLinkPlatformProvider);
    final router = ref.read(routerProvider);

    final sub = platform.links.listen(open);
    ref.onDispose(sub.cancel);

    router.routerDelegate.addListener(_scheduleFlush);
    ref.onDispose(() => router.routerDelegate.removeListener(_scheduleFlush));

    ref.listen(sessionProvider.select((s) => s.status), (_, _) => _scheduleFlush());

    unawaited(
      platform.initialLink().then((uri) {
        if (uri != null && ref.mounted) open(uri);
      }),
    );
    return null;
  }

  /// Opens [uri] now if the player is in the app, otherwise once they are.
  /// Returns false when [uri] is not a link this app opens.
  bool open(Uri uri) {
    final location = DeepLinks.locationFor(uri);
    if (location == null) return false;
    state = location;
    _scheduleFlush();
    return true;
  }

  void _scheduleFlush() {
    if (_flushScheduled || state == null) return;
    _flushScheduled = true;
    scheduleMicrotask(() {
      _flushScheduled = false;
      if (ref.mounted) _flush();
    });
  }

  void _flush() {
    final location = state;
    if (location == null) return;
    if (!ref.read(sessionProvider).isAuthenticated) return;
    final router = ref.read(routerProvider);
    // Wait until the router has left splash / sign-in for the app itself.
    if (router.routerDelegate.currentConfiguration.isEmpty) return;
    // The top screen, pushed ones included.
    final path = router.state.uri.path;
    if (bootPaths.contains(path) || publicPaths.contains(path)) return;

    state = null;
    if (path == location) return;
    if (DeepLinks.tabs.contains(location)) {
      router.go(location);
    } else {
      unawaited(router.push<void>(location));
    }
  }
}
