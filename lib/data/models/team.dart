import '../../core/network/json.dart';
import 'user.dart';

class TeamMember {
  const TeamMember({
    required this.id,
    required this.name,
    required this.avatar,
    this.avatarFrame,
    required this.role,
    required this.roleLabel,
    this.joinedAt,
  });

  factory TeamMember.fromJson(JsonMap json) => TeamMember(
    id: asString(json['id']),
    name: playerNameFrom(json),
    avatar: asString(json['avatar']),
    avatarFrame: asStringOrNull(json['avatar_frame']),
    role: asString(json['role']),
    roleLabel: asString(json['role_label']),
    joinedAt: asDate(json['joined_at']),
  );

  final String id;

  /// In-game name; see [playerNameFrom].
  final String name;
  final String avatar;
  final String? avatarFrame;
  final String role;
  final String roleLabel;
  final DateTime? joinedAt;

  bool get isLeader => role == 'leader';
}

class Team {
  const Team({
    required this.id,
    required this.name,
    required this.size,
    required this.status,
    required this.membersCount,
    required this.isFull,
    required this.leader,
    required this.members,
    required this.isLeader,
    this.inviteCode,
    this.createdAt,
  });

  factory Team.fromJson(JsonMap json) => Team(
    id: asString(json['id']),
    name: asString(json['name']),
    size: asInt(json['size']),
    status: asString(json['status']),
    membersCount: asInt(json['members_count']),
    isFull: asBool(json['is_full']),
    leader: UserSummary.fromJson(asMap(json['leader'])),
    members: mapList(json['members'], TeamMember.fromJson),
    isLeader: asBool(json['is_leader']),
    inviteCode: asStringOrNull(json['invite_code']),
    createdAt: asDate(json['created_at']),
  );

  final String id;
  final String name;
  final int size;
  final String status;
  final int membersCount;
  final bool isFull;
  final UserSummary leader;
  final List<TeamMember> members;
  final bool isLeader;
  final String? inviteCode;
  final DateTime? createdAt;
}

class TeamRequest {
  const TeamRequest({required this.id, required this.user, this.createdAt});

  factory TeamRequest.fromJson(JsonMap json) => TeamRequest(
    id: asInt(json['id']),
    user: UserSummary.fromJson(asMap(json['user'])),
    createdAt: asDate(json['created_at']),
  );

  final int id;
  final UserSummary user;
  final DateTime? createdAt;
}
