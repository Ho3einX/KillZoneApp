import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/session.dart';
import '../../core/network/api_exception.dart';

final unreadCountProvider = NotifierProvider<UnreadController, int>(UnreadController.new);

class UnreadController extends Notifier<int> {
  Timer? _timer;
  bool _paused = false;

  @override
  int build() {
    ref.onDispose(() => _timer?.cancel());
    final authenticated = ref.watch(sessionProvider.select((s) => s.isAuthenticated));
    _timer?.cancel();
    if (authenticated) Future.microtask(poll);
    return 0;
  }

  Future<void> poll() async {
    _timer?.cancel();
    if (_paused || !ref.read(sessionProvider).isAuthenticated) return;
    var next = const Duration(seconds: 60);
    try {
      final result = await ref.read(notificationsRepositoryProvider).unreadCount();
      state = result.count;
      next = result.pollAfter;
    } on ApiException {
      next = const Duration(seconds: 60);
    }
    if (!_paused && ref.mounted) _timer = Timer(next, poll);
  }

  void set(int count) => state = count;

  void pause() {
    _paused = true;
    _timer?.cancel();
  }

  void resume() {
    _paused = false;
    poll();
  }
}
