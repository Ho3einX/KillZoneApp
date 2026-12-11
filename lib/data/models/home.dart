import '../../core/network/json.dart';
import 'misc.dart';
import 'notification.dart';
import 'ranking.dart';
import 'room.dart';
import 'user.dart';
import 'wallet.dart';

class HomeProfile {
  const HomeProfile({
    required this.id,
    required this.name,
    required this.avatar,
    this.avatarFrame,
    required this.score,
    this.rank,
    this.positionInRank,
  });

  factory HomeProfile.fromJson(JsonMap json) => HomeProfile(
    id: asString(json['id']),
    name: playerNameFrom(json),
    avatar: asString(json['avatar']),
    avatarFrame: asStringOrNull(json['avatar_frame']),
    score: asInt(json['score']),
    rank: asMapOrNull(json['rank']) == null ? null : RankTier.fromJson(asMap(json['rank'])),
    positionInRank: asIntOrNull(json['position_in_rank']),
  );

  final String id;

  /// In-game name; see [playerNameFrom].
  final String name;
  final String avatar;
  final String? avatarFrame;
  final int score;
  final RankTier? rank;
  final int? positionInRank;
}

class PublicDeposit {
  const PublicDeposit({required this.name, required this.amount, this.approvedAt});

  factory PublicDeposit.fromJson(JsonMap json) =>
      PublicDeposit(name: playerNameFrom(json), amount: asInt(json['amount']), approvedAt: asDate(json['approved_at']));

  /// In-game name (masked by the backend); see [playerNameFrom].
  final String name;
  final int amount;
  final DateTime? approvedAt;
}

class HomeData {
  const HomeData({
    required this.profile,
    required this.wallet,
    required this.unread,
    required this.banners,
    required this.announcements,
    required this.topPlayers,
    required this.latestDeposits,
    required this.myActiveRooms,
    required this.availableRooms,
  });

  factory HomeData.fromJson(JsonMap json) => HomeData(
    profile: HomeProfile.fromJson(asMap(json['profile'])),
    wallet: WalletBalance.fromJson(asMap(json['wallet'])),
    unread: UnreadCount.fromJson(asMap(json['notifications'])),
    banners: mapList(json['banners'], HomeBanner.fromJson),
    announcements: mapList(json['announcements'], Announcement.fromJson),
    topPlayers: mapList(json['top_players'], TierLeaderboard.fromJson),
    latestDeposits: mapList(json['latest_deposits'], PublicDeposit.fromJson),
    myActiveRooms: mapList(json['my_active_rooms'], Room.fromJson),
    availableRooms: HomeRooms.fromJson(asMap(json['available_rooms'])),
  );

  final HomeProfile profile;
  final WalletBalance wallet;
  final UnreadCount unread;
  final List<HomeBanner> banners;
  final List<Announcement> announcements;
  final List<TierLeaderboard> topPlayers;
  final List<PublicDeposit> latestDeposits;
  final List<Room> myActiveRooms;
  final HomeRooms availableRooms;
}

class HomeRooms {
  const HomeRooms(this.groups);

  factory HomeRooms.fromJson(JsonMap json) {
    final groups = <String, Map<String, List<Room>>>{};
    json.forEach((game, value) {
      final formats = <String, List<Room>>{};
      asMap(value).forEach((format, rooms) => formats[format] = mapList(rooms, Room.fromJson));
      groups[game] = formats;
    });
    return HomeRooms(groups);
  }

  final Map<String, Map<String, List<Room>>> groups;

  List<Room> rooms({String? gameType, String? teamFormat}) {
    final out = <Room>[];
    groups.forEach((game, formats) {
      if (gameType != null && game != gameType) return;
      formats.forEach((format, rooms) {
        if (teamFormat != null && format != teamFormat) return;
        out.addAll(rooms);
      });
    });
    return out;
  }
}
