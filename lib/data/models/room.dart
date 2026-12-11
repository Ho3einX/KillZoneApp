import '../../core/network/json.dart';
import 'user.dart';

class RefundPolicy {
  const RefundPolicy({required this.cancelRefundBps, required this.leaveAllowed, required this.leaveRefundBps});

  factory RefundPolicy.fromJson(JsonMap json) => RefundPolicy(
    cancelRefundBps: asInt(json['cancel_refund_bps'], 10000),
    leaveAllowed: asBool(json['leave_allowed'], true),
    leaveRefundBps: asInt(json['leave_refund_bps'], 10000),
  );

  final int cancelRefundBps;
  final bool leaveAllowed;
  final int leaveRefundBps;
}

class PrizeRow {
  const PrizeRow({required this.label, required this.position, required this.atCurrent, required this.atFull});

  factory PrizeRow.fromJson(JsonMap json) {
    final isPlace = json.containsKey('place');
    final position = asInt(isPlace ? json['place'] : json['rank']);
    return PrizeRow(
      label: isPlace ? 'place' : 'rank',
      position: position,
      atCurrent: asInt(json['estimated_at_current']),
      atFull: asInt(json['estimated_at_full_capacity']),
    );
  }

  final String label;
  final int position;
  final int atCurrent;
  final int atFull;
}

class PrizeProjection {
  const PrizeProjection({
    required this.note,
    required this.distributableAtCurrent,
    required this.distributableAtFull,
    required this.rows,
    this.perKillAmount,
    this.killBudget,
  });

  factory PrizeProjection.fromJson(JsonMap json) => PrizeProjection(
    note: asString(json['note']),
    distributableAtCurrent: asInt(json['distributable_at_current']),
    distributableAtFull: asInt(json['distributable_at_full_capacity']),
    perKillAmount: asIntOrNull(json['per_kill_amount']),
    killBudget: asIntOrNull(json['kill_budget']),
    rows: mapList(json['rows'], PrizeRow.fromJson),
  );

  final String note;
  final int distributableAtCurrent;
  final int distributableAtFull;
  final int? perKillAmount;
  final int? killBudget;
  final List<PrizeRow> rows;
}

class MyRegistration {
  const MyRegistration({
    required this.status,
    required this.statusLabel,
    required this.entryFeePaid,
    this.slotNumber,
    this.seatNumber,
    this.registeredAt,
  });

  factory MyRegistration.fromJson(JsonMap json) => MyRegistration(
    status: asString(json['status']),
    statusLabel: asString(json['status_label']),
    entryFeePaid: asInt(json['entry_fee_paid']),
    slotNumber: asIntOrNull(json['slot_number']),
    seatNumber: asIntOrNull(json['seat_number']),
    registeredAt: asDate(json['registered_at']),
  );

  final String status;
  final String statusLabel;
  final int entryFeePaid;
  final int? slotNumber;
  final int? seatNumber;
  final DateTime? registeredAt;

  bool get isActive => status == 'registered';
}

class Room {
  const Room({
    required this.id,
    required this.displayName,
    required this.code,
    required this.kind,
    required this.kindLabel,
    required this.gameType,
    required this.gameTypeLabel,
    required this.teamFormat,
    required this.teamFormatLabel,
    required this.playerCapacity,
    required this.slotSize,
    required this.slotCount,
    required this.registeredCount,
    required this.freeSeats,
    required this.isFree,
    required this.entryFee,
    required this.entryFeeLabel,
    required this.platformFeeBps,
    required this.refundPolicy,
    required this.payoutModel,
    required this.payoutModelLabel,
    required this.sponsorAmount,
    required this.projection,
    required this.status,
    required this.statusLabel,
    required this.startMode,
    this.description,
    this.rules,
    this.imageFileId,
    this.startAt,
    this.registrationDeadline,
    this.startedAt,
    this.completedAt,
    this.cancelledAt,
    this.myRegistration,
  });

  factory Room.fromJson(JsonMap json) {
    final payoutConfig = asMap(json['payout_config']);
    return Room(
      id: asString(json['id']),
      displayName: asString(json['display_name']),
      code: asInt(json['code']),
      kind: asString(json['kind'], 'room'),
      kindLabel: asString(json['kind_label']),
      gameType: asString(json['game_type']),
      gameTypeLabel: asString(json['game_type_label']),
      teamFormat: asString(json['team_format']),
      teamFormatLabel: asString(json['team_format_label']),
      playerCapacity: asInt(json['player_capacity']),
      slotSize: asInt(json['slot_size'], 1),
      slotCount: asInt(json['slot_count']),
      registeredCount: asInt(json['registered_count']),
      freeSeats: asInt(json['free_seats']),
      isFree: asBool(json['is_free']),
      entryFee: asInt(json['entry_fee']),
      entryFeeLabel: asString(json['entry_fee_label']),
      platformFeeBps: asInt(json['platform_fee_bps']),
      refundPolicy: RefundPolicy.fromJson(asMap(json['refund_policy'])),
      payoutModel: asString(json['payout_model'], 'none'),
      payoutModelLabel: asString(json['payout_model_label']),
      sponsorAmount: asInt(payoutConfig['sponsor_amount']),
      projection: PrizeProjection.fromJson(asMap(json['projection'])),
      description: asStringOrNull(json['description']),
      rules: asStringOrNull(json['rules']),
      imageFileId: asStringOrNull(json['image_file_id']),
      startMode: asString(json['start_mode']),
      startAt: asDate(json['start_at']),
      registrationDeadline: asDate(json['registration_deadline']),
      status: asString(json['status']),
      statusLabel: asString(json['status_label']),
      startedAt: asDate(json['started_at']),
      completedAt: asDate(json['completed_at']),
      cancelledAt: asDate(json['cancelled_at']),
      myRegistration: asMapOrNull(json['my_registration']) == null
          ? null
          : MyRegistration.fromJson(asMap(json['my_registration'])),
    );
  }

  final String id;

  /// The room's title (a room's `display_name`, not a player name).
  final String displayName;
  final int code;
  final String kind;
  final String kindLabel;
  final String gameType;
  final String gameTypeLabel;
  final String teamFormat;
  final String teamFormatLabel;
  final int playerCapacity;
  final int slotSize;
  final int slotCount;
  final int registeredCount;
  final int freeSeats;
  final bool isFree;
  final int entryFee;
  final String entryFeeLabel;
  final int platformFeeBps;
  final RefundPolicy refundPolicy;
  final String payoutModel;
  final String payoutModelLabel;
  final int sponsorAmount;
  final PrizeProjection projection;
  final String status;
  final String statusLabel;
  final String startMode;
  final String? description;
  final String? rules;
  final String? imageFileId;
  final DateTime? startAt;
  final DateTime? registrationDeadline;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final DateTime? cancelledAt;
  final MyRegistration? myRegistration;

  bool get isTeamFormat => slotSize > 1;
  bool get isBattleRoyale => gameType == 'battle_royale';
  bool get isOpen => status == 'open';
  bool get isRegistered => myRegistration?.isActive ?? false;
  bool get canMoveSeat => status == 'open' || status == 'full' || status == 'locked';
  bool get hasPrize => payoutModel != 'none';
  int get prizePool => projection.distributableAtFull;
  double get fillRatio => playerCapacity == 0 ? 0 : (registeredCount / playerCapacity).clamp(0, 1).toDouble();
}

class Seat {
  const Seat({required this.seatNumber, required this.occupied, this.player, this.registeredWithTeam});

  factory Seat.fromJson(JsonMap json) => Seat(
    seatNumber: asInt(json['seat_number']),
    occupied: asBool(json['occupied']),
    player: asMapOrNull(json['player']) == null ? null : UserSummary.fromJson(asMap(json['player'])),
    registeredWithTeam: asStringOrNull(asMapOrNull(json['registered_with_team'])?['name']),
  );

  final int seatNumber;
  final bool occupied;
  final UserSummary? player;
  final String? registeredWithTeam;
}

class Slot {
  const Slot({required this.slotNumber, required this.seats, this.pendingInvitations = 0});

  factory Slot.fromJson(JsonMap json) => Slot(
    slotNumber: asInt(json['slot_number']),
    seats: mapList(json['seats'], Seat.fromJson),
    pendingInvitations: asInt(json['pending_invitations']),
  );

  final int slotNumber;
  final List<Seat> seats;
  final int pendingInvitations;

  int get occupiedCount => seats.where((s) => s.occupied).length;
  int get freeCount => seats.length - occupiedCount;
  int get openCount => (freeCount - pendingInvitations).clamp(0, seats.length);
  Seat? get firstFreeSeat => seats.where((s) => !s.occupied).firstOrNull;
  bool hasPlayer(String? id) => id != null && seats.any((s) => s.player?.id == id);
  bool get isFull => seats.every((s) => s.occupied);
  bool get isEmpty => seats.every((s) => !s.occupied);
  String? get teamName => seats.map((s) => s.registeredWithTeam).whereType<String>().firstOrNull;
}

class RoomSlots {
  const RoomSlots({required this.roomId, required this.movementLocked, required this.slots});

  factory RoomSlots.fromJson(JsonMap json) => RoomSlots(
    roomId: asString(json['room_id']),
    movementLocked: asBool(json['movement_locked']),
    slots: mapList(json['slots'], Slot.fromJson),
  );

  final String roomId;
  final bool movementLocked;
  final List<Slot> slots;

  /// The same seating with [name] on every seat taken by [userId]. The seats
  /// payload carries no `codm_username`, so the lobby uses this to show the
  /// signed-in player's own in-game name from their profile.
  RoomSlots withPlayerName(String? userId, String? name) {
    final n = name?.trim() ?? '';
    if (userId == null || n.isEmpty) return this;
    return RoomSlots(
      roomId: roomId,
      movementLocked: movementLocked,
      slots: [
        for (final slot in slots)
          Slot(
            slotNumber: slot.slotNumber,
            pendingInvitations: slot.pendingInvitations,
            seats: [
              for (final seat in slot.seats)
                seat.player?.id == userId
                    ? Seat(
                        seatNumber: seat.seatNumber,
                        occupied: seat.occupied,
                        player: seat.player!.withName(n),
                        registeredWithTeam: seat.registeredWithTeam,
                      )
                    : seat,
            ],
          ),
      ],
    );
  }
}

class RegistrationResult {
  const RegistrationResult({required this.status, required this.entryFeePaid, this.slotNumber, this.seatNumber});

  factory RegistrationResult.fromJson(JsonMap json) => RegistrationResult(
    status: asString(json['status']),
    entryFeePaid: asInt(json['entry_fee_paid']),
    slotNumber: asIntOrNull(json['slot_number']),
    seatNumber: asIntOrNull(json['seat_number']),
  );

  final String status;
  final int entryFeePaid;
  final int? slotNumber;
  final int? seatNumber;
}

class RoomInvitation {
  const RoomInvitation({
    required this.id,
    required this.kind,
    required this.status,
    required this.statusLabel,
    required this.roomId,
    required this.roomName,
    required this.roomEntryFee,
    required this.roomIsFree,
    this.teamName,
    this.failReasonLabel,
    this.slotNumber,
    this.createdAt,
    this.inviter,
    this.invitee,
  });

  factory RoomInvitation.fromJson(JsonMap json) {
    final room = asMap(json['room']);
    final team = asMapOrNull(json['team']);
    final inviter = asMapOrNull(json['inviter']);
    final invitee = asMapOrNull(json['invitee']);
    return RoomInvitation(
      id: asString(json['id']),
      kind: asString(json['kind']),
      status: asString(json['status']),
      statusLabel: asString(json['status_label']),
      failReasonLabel: asStringOrNull(json['fail_reason_label']),
      roomId: asString(room['id']),
      roomName: asString(room['display_name']),
      roomEntryFee: asInt(room['entry_fee']),
      roomIsFree: asBool(room['is_free']),
      teamName: asStringOrNull(team?['name']),
      slotNumber: asIntOrNull(json['slot_number']),
      createdAt: asDate(json['created_at']),
      inviter: inviter == null ? null : UserSummary.fromJson(inviter),
      invitee: invitee == null ? null : UserSummary.fromJson(invitee),
    );
  }

  final String id;
  final String kind;
  final String status;
  final String statusLabel;
  final String? failReasonLabel;
  final String roomId;
  final String roomName;
  final int roomEntryFee;
  final bool roomIsFree;
  final String? teamName;
  final int? slotNumber;
  final DateTime? createdAt;
  final UserSummary? inviter;
  final UserSummary? invitee;

  bool get isPending => status == 'pending';
  bool get isAccepted => status == 'accepted';

  String get fromLabel => inviter?.name ?? teamName ?? 'KILLZONE';
}

class ResultPlacement {
  const ResultPlacement({required this.position, required this.label});

  final int position;
  final String label;
}

class ResultPlayer {
  const ResultPlayer({
    required this.userId,
    required this.name,
    this.kills,
    this.prize,
    this.slotNumber,
    this.absent = false,
  });

  final String userId;

  /// In-game name; see [playerNameFrom].
  final String name;
  final int? kills;
  final int? prize;
  final int? slotNumber;
  final bool absent;
}

class RoomResult {
  const RoomResult({
    required this.roomName,
    required this.roomStatus,
    required this.payoutModel,
    required this.statusLabel,
    required this.version,
    required this.mode,
    required this.players,
    required this.placements,
    this.note,
    this.publishedAt,
  });

  factory RoomResult.fromJson(JsonMap json) {
    final room = asMap(json['room']);
    final result = asMap(json['result']);
    final payload = asMap(result['payload']);
    final participants = <String, JsonMap>{
      for (final p in asList(json['participants']).whereType<Map<Object?, Object?>>())
        asString(asMap(p)['user_id']): asMap(p),
    };
    final rows = <String, JsonMap>{
      for (final p in asList(payload['players']).whereType<Map<Object?, Object?>>())
        asString(asMap(p)['user_id']): asMap(p),
    };
    String nameOf(String id) {
      final p = participants[id];
      final name = p == null ? '' : playerNameFrom(p);
      return name.isEmpty ? '—' : name;
    }

    String slotLabel(int slot) {
      final names = participants.entries
          .where((e) => asIntOrNull(e.value['slot_number']) == slot)
          .map((e) => playerNameFrom(e.value))
          .where((n) => n.isNotEmpty)
          .toList();
      return names.isEmpty ? 'جایگاه $slot' : names.join('، ');
    }

    final players =
        {...participants.keys, ...rows.keys}
            .map(
              (id) => ResultPlayer(
                userId: id,
                name: nameOf(id),
                kills: asIntOrNull(rows[id]?['kills']),
                prize: asIntOrNull(rows[id]?['prize']),
                slotNumber: asIntOrNull(participants[id]?['slot_number']),
                absent: asBool(participants[id]?['absent']),
              ),
            )
            .toList()
          ..sort((a, b) => (b.kills ?? b.prize ?? -1).compareTo(a.kills ?? a.prize ?? -1));
    final placements = <ResultPlacement>[];
    for (final key in const ['placements', 'winners']) {
      for (final p in asList(payload[key]).whereType<Map<Object?, Object?>>()) {
        final m = asMap(p);
        final user = asStringOrNull(m['user_id']);
        final slot = asIntOrNull(m['slot_number']);
        placements.add(
          ResultPlacement(
            position: asInt(m['place'] ?? m['rank']),
            label: user != null ? nameOf(user) : (slot != null ? slotLabel(slot) : '—'),
          ),
        );
      }
    }
    placements.sort((a, b) => a.position.compareTo(b.position));
    return RoomResult(
      roomName: asString(room['display_name']),
      roomStatus: asString(room['status']),
      payoutModel: asString(room['payout_model']),
      statusLabel: asString(result['status_label']),
      version: asInt(result['version'], 1),
      mode: asString(payload['mode']),
      players: players,
      placements: placements,
      note: asStringOrNull(payload['note']),
      publishedAt: asDate(result['published_at']),
    );
  }

  final String roomName;
  final String roomStatus;
  final String payoutModel;
  final String statusLabel;
  final int version;
  final String mode;
  final List<ResultPlayer> players;
  final List<ResultPlacement> placements;
  final String? note;
  final DateTime? publishedAt;
}
