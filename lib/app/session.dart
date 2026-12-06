import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config/app_config.dart';
import '../core/network/api_exception.dart';
import '../core/network/error_messages.dart';
import '../data/models/misc.dart';
import 'providers.dart';

enum SessionStatus { booting, offline, misconfigured, maintenance, unauthenticated, authenticated }

class SessionState {
  const SessionState({required this.status, this.info, this.notice, this.error});

  final SessionStatus status;
  final SystemInfo? info;
  final String? notice;
  final Object? error;

  bool get isAuthenticated => status == SessionStatus.authenticated;

  SessionState copyWith({SessionStatus? status, SystemInfo? info, String? Function()? notice, Object? Function()? error}) =>
      SessionState(
        status: status ?? this.status,
        info: info ?? this.info,
        notice: notice == null ? this.notice : notice(),
        error: error == null ? this.error : error(),
      );
}

final sessionProvider = NotifierProvider<SessionController, SessionState>(SessionController.new);

class SessionController extends Notifier<SessionState> {
  @override
  SessionState build() => const SessionState(status: SessionStatus.booting);

  Future<void> bootstrap() async {
    if (!AppConfig.isConfigured) {
      state = const SessionState(status: SessionStatus.misconfigured, notice: ErrorMessages.notConfigured);
      return;
    }
    state = state.copyWith(status: SessionStatus.booting, error: () => null);
    final auth = ref.read(authRepositoryProvider);
    try {
      final info = await auth.systemInfo();
      if (info.maintenance) {
        state = SessionState(status: SessionStatus.maintenance, info: info);
        return;
      }
      final hasSession = await auth.hasSession();
      if (!hasSession) {
        state = SessionState(status: SessionStatus.unauthenticated, info: info);
        return;
      }
      try {
        await ref.read(profileRepositoryProvider).me();
      } on ApiException catch (e) {
        if (e.kind == ApiErrorKind.unauthorized || !await auth.hasSession()) {
          state = SessionState(status: SessionStatus.unauthenticated, info: info, notice: e.message);
          return;
        }
      }
      state = SessionState(status: SessionStatus.authenticated, info: info);
    } on ApiException catch (e) {
      state = SessionState(
        status: e.kind == ApiErrorKind.maintenance ? SessionStatus.maintenance : SessionStatus.offline,
        error: e,
      );
    }
  }

  void signedIn() => state = state.copyWith(status: SessionStatus.authenticated, notice: () => null);

  Future<void> logout() async {
    try {
      await ref.read(authRepositoryProvider).logout();
    } on ApiException {
      await ref.read(sessionStoreProvider).clearTokens();
    }
    state = state.copyWith(status: SessionStatus.unauthenticated, notice: () => null);
  }

  void signedOutEverywhere(String message) =>
      state = state.copyWith(status: SessionStatus.unauthenticated, notice: () => message);

  void expired(ApiException reason) {
    if (state.status != SessionStatus.authenticated) return;
    scheduleMicrotask(() {
      state = state.copyWith(status: SessionStatus.unauthenticated, notice: () => reason.message);
    });
  }

  void consumeNotice() {
    if (state.notice != null) state = state.copyWith(notice: () => null);
  }
}
