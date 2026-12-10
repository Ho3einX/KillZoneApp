import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config/app_config.dart';
import '../core/network/api_client.dart';
import '../core/network/certificate_pinning.dart';
import '../core/storage/session_store.dart';
import '../data/repositories/auth_repository.dart';
import '../data/repositories/community_repository.dart';
import '../data/repositories/profile_repository.dart';
import '../data/repositories/rooms_repository.dart';
import '../data/repositories/teams_repository.dart';
import '../data/repositories/uploads_repository.dart';
import '../data/repositories/wallet_repository.dart';
import 'session.dart';

/// TLS pinning settings from `--dart-define` (off unless a pin is supplied).
final pinningConfigProvider = Provider<PinningConfig>((ref) => PinningConfig.fromEnvironment());

final sessionStoreProvider = Provider<SessionStore>((ref) => SecureSessionStore());

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(
    baseUrl: AppConfig.normalizedBaseUrl,
    store: ref.watch(sessionStoreProvider),
    onSessionExpired: (reason) => ref.read(sessionProvider.notifier).expired(reason),
    pinning: ref.watch(pinningConfigProvider),
  );
});

final authRepositoryProvider = Provider((ref) => AuthRepository(ref.watch(apiClientProvider)));
final profileRepositoryProvider = Provider((ref) => ProfileRepository(ref.watch(apiClientProvider)));
final roomsRepositoryProvider = Provider((ref) => RoomsRepository(ref.watch(apiClientProvider)));
final teamsRepositoryProvider = Provider((ref) => TeamsRepository(ref.watch(apiClientProvider)));
final walletRepositoryProvider = Provider((ref) => WalletRepository(ref.watch(apiClientProvider)));
final uploadsRepositoryProvider = Provider((ref) => UploadsRepository(ref.watch(apiClientProvider)));
final rankingsRepositoryProvider = Provider((ref) => RankingsRepository(ref.watch(apiClientProvider)));
final notificationsRepositoryProvider = Provider((ref) => NotificationsRepository(ref.watch(apiClientProvider)));
final ticketsRepositoryProvider = Provider((ref) => TicketsRepository(ref.watch(apiClientProvider)));

final accessTokenProvider = FutureProvider.autoDispose<String?>((ref) async {
  ref.watch(sessionProvider);
  return (await ref.watch(sessionStoreProvider).readTokens())?.accessToken;
});
