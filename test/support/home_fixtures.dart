import 'package:dio/dio.dart';

import 'fake_adapter.dart';
import 'leaderboard_fixtures.dart';
import 'rank_fixtures.dart';

/// `GET /home` for a silver player; [rank] overrides the profile's tier
/// (pass `null` with [noRank] for a player without one).
Map<String, Object?> homeJson({Map<String, Object?>? rank, bool noRank = false, int balance = 1250000}) => {
  'profile': {
    'id': 'u-1',
    'display_name': 'Solo Player',
    'avatar': 'avatar_skull',
    'score': 620,
    'rank': noRank ? null : (rank ?? seedTiersJson()[2]),
    'position_in_rank': noRank ? null : 7,
  },
  'wallet': {'available': balance, 'reserved': 0, 'total': balance},
  'notifications': {'unread_count': 0, 'poll_after_seconds': 30},
  'banners': <Object?>[],
  'announcements': <Object?>[],
  'top_players': <Object?>[],
  'latest_deposits': <Object?>[],
  'my_active_rooms': <Object?>[],
  'available_rooms': {
    'battle_royale': {'solo': <Object?>[], 'duo': <Object?>[], 'squad': <Object?>[]},
    'multiplayer': {'solo': <Object?>[], 'duo': <Object?>[], 'squad': <Object?>[]},
  },
};

/// Routes the home screen's requests (`/home`, `/me`, invitations) to fixtures.
ResponseBody homeHandler(RequestOptions o, {Map<String, Object?>? home}) {
  final p = o.path;
  if (p.endsWith('/home')) return jsonBody(200, ok(home ?? homeJson()));
  if (p.endsWith('/me')) return jsonBody(200, ok({...meJson(), 'score': 620}));
  return jsonBody(
    200,
    ok({
      'items': <Object?>[],
      'pagination': {'page': 1, 'per_page': 20, 'total': 0, 'total_pages': 1},
    }),
  );
}
