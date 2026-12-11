import '../../core/network/json.dart';
import 'ranking.dart';
import 'misc.dart';

/// The name shown for a player anywhere in the app: the in-game (CODM) name,
/// `codm_username`. The app never shows the account's `display_name`.
///
/// Backend gap: some payloads carry only `id`, `display_name` and `avatar` for
/// a player (home profile, top players, public deposits, tier and season
/// leaderboards, room seats, room results, teams, invitations). There, and only
/// there, `display_name` stands in until the API adds `codm_username`; as soon
/// as a payload carries `codm_username`, it wins.
String playerNameFrom(JsonMap json) {
  final ign = asStringOrNull(json['codm_username'])?.trim() ?? '';
  return ign.isNotEmpty ? ign : asString(json['display_name']).trim();
}

class Privacy {
  const Privacy({
    required this.showCodmUid,
    required this.showRank,
    required this.showScore,
    required this.showBadges,
    required this.showMatches,
    required this.showJoinDate,
  });

  factory Privacy.fromJson(JsonMap json) => Privacy(
    showCodmUid: asBool(json['show_codm_uid']),
    showRank: asBool(json['show_rank'], true),
    showScore: asBool(json['show_score'], true),
    showBadges: asBool(json['show_badges'], true),
    showMatches: asBool(json['show_matches'], true),
    showJoinDate: asBool(json['show_join_date'], true),
  );

  final bool showCodmUid;
  final bool showRank;
  final bool showScore;
  final bool showBadges;
  final bool showMatches;
  final bool showJoinDate;

  JsonMap toJson() => {
    'show_codm_uid': showCodmUid,
    'show_rank': showRank,
    'show_score': showScore,
    'show_badges': showBadges,
    'show_matches': showMatches,
    'show_join_date': showJoinDate,
  };

  Privacy copyWith({
    bool? showCodmUid,
    bool? showRank,
    bool? showScore,
    bool? showBadges,
    bool? showMatches,
    bool? showJoinDate,
  }) => Privacy(
    showCodmUid: showCodmUid ?? this.showCodmUid,
    showRank: showRank ?? this.showRank,
    showScore: showScore ?? this.showScore,
    showBadges: showBadges ?? this.showBadges,
    showMatches: showMatches ?? this.showMatches,
    showJoinDate: showJoinDate ?? this.showJoinDate,
  );
}

class MaskedCard {
  const MaskedCard({required this.masked, required this.holder, this.confirmedAt});

  factory MaskedCard.fromJson(JsonMap json) => MaskedCard(
    masked: asString(json['masked']),
    holder: asString(json['holder']),
    confirmedAt: asDate(json['confirmed_at']),
  );

  final String masked;
  final String holder;
  final DateTime? confirmedAt;

  String get last4 => masked.length >= 4 ? masked.substring(masked.length - 4) : masked;
}

class Me {
  const Me({
    required this.id,
    required this.email,
    required this.codmUid,
    required this.codmUsername,
    required this.phone,
    required this.avatar,
    this.avatarFrame,
    this.avatarFrameChoice = 'auto',
    required this.status,
    required this.statusLabel,
    required this.score,
    required this.privacy,
    required this.bankCard,
    required this.joinedAt,
  });

  factory Me.fromJson(JsonMap json) => Me(
    id: asString(json['id']),
    email: asString(json['email']),
    codmUid: asString(json['codm_uid']),
    codmUsername: asString(json['codm_username']),
    phone: asString(json['phone']),
    avatar: asString(json['avatar']),
    avatarFrame: asStringOrNull(json['avatar_frame']),
    avatarFrameChoice: asString(json['avatar_frame_choice'], 'auto'),
    status: asString(json['status']),
    statusLabel: asString(json['status_label']),
    score: asInt(json['score']),
    privacy: Privacy.fromJson(asMap(json['privacy'])),
    bankCard: asMapOrNull(json['bank_card']) == null ? null : MaskedCard.fromJson(asMap(json['bank_card'])),
    joinedAt: asDate(json['joined_at']),
  );

  final String id;
  final String email;
  final String codmUid;

  /// The in-game (CODM) name: the only name the app shows for the player.
  final String codmUsername;
  final String phone;
  final String avatar;

  /// The frame everyone sees around the avatar (null = no frame).
  final String? avatarFrame;

  /// The stored choice: `auto`, `none` or a frame key.
  final String avatarFrameChoice;
  final String status;
  final String statusLabel;
  final int score;
  final Privacy privacy;
  final MaskedCard? bankCard;
  final DateTime? joinedAt;
}

class UserSummary {
  const UserSummary({required this.id, required this.name, required this.avatar, this.avatarFrame});

  factory UserSummary.fromJson(JsonMap json) => UserSummary(
    id: asString(json['id']),
    name: playerNameFrom(json),
    avatar: asString(json['avatar']),
    avatarFrame: asStringOrNull(json['avatar_frame']),
  );

  final String id;

  /// In-game name; see [playerNameFrom].
  final String name;
  final String avatar;
  final String? avatarFrame;

  UserSummary withName(String name) => UserSummary(id: id, name: name, avatar: avatar, avatarFrame: avatarFrame);
}

class RecentMatch {
  const RecentMatch({required this.roomId, required this.roomName, required this.completedAt});

  factory RecentMatch.fromJson(JsonMap json) => RecentMatch(
    roomId: asString(json['room_id']),
    roomName: asString(json['display_name']),
    completedAt: asDate(json['completed_at']),
  );

  final String roomId;

  /// The room's title (a room's `display_name`, not a player's).
  final String roomName;
  final DateTime? completedAt;
}

class PublicProfile {
  const PublicProfile({
    required this.id,
    required this.name,
    required this.avatar,
    this.avatarFrame,
    this.codmUid,
    this.score,
    this.joinedAt,
    this.rank,
    this.badges,
    this.completedMatches,
    this.recentMatches = const [],
  });

  factory PublicProfile.fromJson(JsonMap json) {
    final matches = asMapOrNull(json['matches']);
    return PublicProfile(
      id: asString(json['id']),
      name: playerNameFrom(json),
      avatar: asString(json['avatar']),
      avatarFrame: asStringOrNull(json['avatar_frame']),
      codmUid: asStringOrNull(json['codm_uid']),
      score: asIntOrNull(json['score']),
      joinedAt: asDate(json['joined_at']),
      rank: asMapOrNull(json['rank']) == null ? null : RankTier.fromJson(asMap(json['rank'])),
      badges: json.containsKey('badges') ? mapList(json['badges'], Badge.fromJson) : null,
      completedMatches: matches == null ? null : asInt(matches['completed_matches']),
      recentMatches: matches == null ? const [] : mapList(matches['recent'], RecentMatch.fromJson),
    );
  }

  final String id;

  /// In-game name; see [playerNameFrom].
  final String name;
  final String avatar;
  final String? avatarFrame;
  final String? codmUid;
  final int? score;
  final DateTime? joinedAt;
  final RankTier? rank;
  final List<Badge>? badges;
  final int? completedMatches;
  final List<RecentMatch> recentMatches;
}

class Restriction {
  const Restriction({
    required this.type,
    required this.typeLabel,
    required this.reason,
    required this.statusLabel,
    this.startsAt,
    this.endsAt,
  });

  factory Restriction.fromJson(JsonMap json) => Restriction(
    type: asString(json['type']),
    typeLabel: asString(json['type_label']),
    reason: asStringOrNull(json['reason']),
    statusLabel: asString(json['status_label']),
    startsAt: asDate(json['starts_at']),
    endsAt: asDate(json['ends_at']),
  );

  final String type;
  final String typeLabel;
  final String? reason;
  final String statusLabel;
  final DateTime? startsAt;
  final DateTime? endsAt;
}
