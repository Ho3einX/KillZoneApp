import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/auth/login_screen.dart';
import '../features/auth/otp_screen.dart';
import '../features/auth/register_screen.dart';
import '../features/auth/splash_screen.dart';
import '../features/home/home_screen.dart';
import '../features/leaderboard/leaderboard_screen.dart';
import '../features/leaderboard/season_leaderboard_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/profile/edit_profile_screen.dart';
import '../features/profile/frames_screen.dart';
import '../features/profile/match_history_screen.dart';
import '../features/profile/player_profile_screen.dart';
import '../features/profile/privacy_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/ranks/rank_ladder_screen.dart';
import '../features/ranks/rank_widgets.dart';
import '../features/rooms/lobby_screen.dart';
import '../features/rooms/my_rooms_screen.dart';
import '../features/rooms/results_screen.dart';
import '../features/rooms/room_detail_screen.dart';
import '../features/rooms/rooms_screen.dart';
import '../features/rooms/tournaments_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/support/new_ticket_screen.dart';
import '../features/support/support_screen.dart';
import '../features/support/ticket_screen.dart';
import '../features/teams/team_inbox_screen.dart';
import '../features/teams/team_screen.dart';
import '../features/teams/teams_screen.dart';
import '../features/wallet/bank_card_screen.dart';
import '../features/wallet/deposit_screen.dart';
import '../features/wallet/wallet_screen.dart';
import '../features/wallet/withdraw_screen.dart';
import 'app_shell.dart';
import 'session.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

/// Sign-in screens, shown only while signed out.
const publicPaths = {'/login', '/otp', '/register'};

/// Boot screens, shown while the session is starting.
const bootPaths = {'/splash'};

String? sessionRedirect(SessionStatus status, String location) {
  final path = Uri.parse(location).path;
  switch (status) {
    case SessionStatus.booting:
    case SessionStatus.offline:
    case SessionStatus.misconfigured:
    case SessionStatus.maintenance:
      return bootPaths.contains(path) ? null : '/splash';
    case SessionStatus.unauthenticated:
      return publicPaths.contains(path) ? null : '/login';
    case SessionStatus.authenticated:
      return publicPaths.contains(path) || bootPaths.contains(path) ? '/home' : null;
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final status = ValueNotifier<SessionStatus>(ref.read(sessionProvider).status);
  ref.listen(sessionProvider.select((s) => s.status), (_, next) => status.value = next);
  ref.onDispose(status.dispose);

  GoRoute page(String path, Widget Function(GoRouterState state) builder) =>
      GoRoute(path: path, parentNavigatorKey: rootNavigatorKey, builder: (context, state) => builder(state));

  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: status,
    redirect: (context, state) => sessionRedirect(status.value, state.matchedLocation),
    routes: [
      page('/splash', (_) => const SplashScreen()),
      page('/login', (_) => const LoginScreen()),
      page('/otp', (s) => OtpScreen(email: s.uri.queryParameters['email'] ?? '')),
      page('/register', (_) => const RegisterScreen()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: '/home', builder: (_, _) => const HomeScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/rooms', builder: (_, _) => const RoomsScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/leaderboard', builder: (_, _) => const LeaderboardScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/wallet', builder: (_, _) => const WalletScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/notifications', builder: (_, _) => const NotificationsScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen())],
          ),
        ],
      ),
      page('/room/:id', (s) => RoomDetailScreen(roomId: s.pathParameters['id']!)),
      page('/room/:id/lobby', (s) => LobbyScreen(roomId: s.pathParameters['id']!)),
      page('/room/:id/results', (s) => ResultsScreen(roomId: s.pathParameters['id']!)),
      page('/my-rooms', (_) => const MyRoomsScreen()),
      page('/tournaments', (_) => const TournamentsScreen()),
      page('/deposit', (_) => const DepositScreen()),
      page('/withdraw', (_) => const WithdrawScreen()),
      page('/bank-card', (_) => const BankCardScreen()),
      page('/edit-profile', (_) => const EditProfileScreen()),
      page('/privacy', (_) => const PrivacyScreen()),
      page(framesRoute, (_) => const FramesScreen()),
      page('/settings', (_) => const SettingsScreen()),
      page('/player/:id', (s) => PlayerProfileScreen(userId: s.pathParameters['id']!)),
      page('/match-history', (_) => const MatchHistoryScreen()),
      page(rankLadderRoute, (_) => const RankLadderScreen()),
      page('/season/:id', (s) => SeasonLeaderboardScreen(seasonId: int.tryParse(s.pathParameters['id'] ?? '') ?? 0)),
      page('/support', (_) => const SupportScreen()),
      page('/support/new', (_) => const NewTicketScreen()),
      page('/ticket/:id', (s) => TicketScreen(ticketId: s.pathParameters['id']!)),
      page('/teams', (_) => const TeamsScreen()),
      page('/team/:id', (s) => TeamScreen(teamId: s.pathParameters['id']!)),
      page('/team-inbox', (_) => const TeamInboxScreen()),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
