import '../../core/network/json.dart';
import 'user.dart';

class RankTier {
  const RankTier({
    required this.id,
    required this.name,
    required this.order,
    required this.minScore,
    this.maxScore,
    this.iconFileId,
    this.leaderboardSize = 30,
  });

  factory RankTier.fromJson(JsonMap json) => RankTier(
    id: asInt(json['id']),
    name: asString(json['name']),
    order: asInt(json['order']),
    minScore: asInt(json['min_score']),
    maxScore: asIntOrNull(json['max_score']),
    iconFileId: asStringOrNull(json['icon_file_id']),
    leaderboardSize: asInt(json['leaderboard_size'], 30),
  );

  final int id;
  final String name;
  final int order;
  final int minScore;
  final int? maxScore;
  final String? iconFileId;
  final int leaderboardSize;
}

class LeaderboardEntry {
  const LeaderboardEntry({
    required this.id,
    required this.name,
    required this.avatar,
    this.avatarFrame,
    required this.position,
    this.score,
    this.rankName,
  });

  factory LeaderboardEntry.fromJson(JsonMap json) => LeaderboardEntry(
    id: asString(json['id']),
    name: playerNameFrom(json),
    avatar: asString(json['avatar']),
    avatarFrame: asStringOrNull(json['avatar_frame']),
    position: asInt(json['position'] ?? json['position_in_rank']),
    score: asIntOrNull(json['score']),
    rankName: asStringOrNull(json['rank_name']),
  );

  final String id;

  /// In-game name; see [playerNameFrom].
  final String name;
  final String avatar;
  final String? avatarFrame;
  final int position;
  final int? score;
  final String? rankName;

  /// This entry with [name] when it belongs to [userId]. Leaderboard rows
  /// carry no `codm_username`, so the signed-in player's own row takes the
  /// in-game name from their profile.
  LeaderboardEntry withNameFor(String? userId, String? name) {
    final n = name?.trim() ?? '';
    if (userId == null || id != userId || n.isEmpty || n == this.name) return this;
    return LeaderboardEntry(
      id: id,
      name: n,
      avatar: avatar,
      avatarFrame: avatarFrame,
      position: position,
      score: score,
      rankName: rankName,
    );
  }
}

class TierLeaderboard {
  const TierLeaderboard({required this.tier, required this.items});

  factory TierLeaderboard.fromJson(JsonMap json) => TierLeaderboard(
    tier: RankTier.fromJson(asMap(json['tier'])),
    items: mapList(json['items'], LeaderboardEntry.fromJson),
  );

  final RankTier tier;
  final List<LeaderboardEntry> items;
}

class MyRank {
  const MyRank({required this.score, this.tier, this.positionInTier, this.nextTier, this.pointsToNextTier});

  factory MyRank.fromJson(JsonMap json) => MyRank(
    score: asInt(json['score']),
    tier: asMapOrNull(json['tier']) == null ? null : RankTier.fromJson(asMap(json['tier'])),
    positionInTier: asIntOrNull(json['position_in_tier']),
    nextTier: asMapOrNull(json['next_tier']) == null ? null : RankTier.fromJson(asMap(json['next_tier'])),
    pointsToNextTier: asIntOrNull(json['points_to_next_tier']),
  );

  final int score;
  final RankTier? tier;
  final int? positionInTier;
  final RankTier? nextTier;
  final int? pointsToNextTier;
}

class ScoreChange {
  const ScoreChange({
    required this.id,
    required this.previousScore,
    required this.delta,
    required this.newScore,
    required this.reason,
    required this.source,
    this.roomId,
    this.seasonId,
    this.createdAt,
  });

  factory ScoreChange.fromJson(JsonMap json) => ScoreChange(
    id: asInt(json['id']),
    previousScore: asInt(json['previous_score']),
    delta: asInt(json['delta']),
    newScore: asInt(json['new_score']),
    reason: asString(json['reason']),
    source: asString(json['source']),
    roomId: asStringOrNull(json['room_id']),
    seasonId: asIntOrNull(json['season_id']),
    createdAt: asDate(json['created_at']),
  );

  final int id;
  final int previousScore;
  final int delta;
  final int newScore;
  final String reason;
  final String source;
  final String? roomId;
  final int? seasonId;
  final DateTime? createdAt;
}

class Season {
  const Season({
    required this.id,
    required this.number,
    required this.name,
    required this.status,
    this.startsAt,
    this.endsAt,
    this.secondsRemaining,
    this.rolloverRule,
  });

  factory Season.fromJson(JsonMap json) => Season(
    id: asInt(json['id']),
    number: asInt(json['number']),
    name: asString(json['name']),
    status: asString(json['status']),
    startsAt: asDate(json['starts_at']),
    endsAt: asDate(json['ends_at']),
    secondsRemaining: asIntOrNull(json['seconds_remaining']),
    rolloverRule: asStringOrNull(json['rollover_rule']),
  );

  final int id;
  final int number;
  final String name;
  final String status;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final int? secondsRemaining;
  final String? rolloverRule;
}

class SeasonLeaderboard {
  const SeasonLeaderboard({required this.season, required this.items, required this.hasMore, required this.page});

  final Season season;
  final List<LeaderboardEntry> items;
  final bool hasMore;
  final int page;
}
