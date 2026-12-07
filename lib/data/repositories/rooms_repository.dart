import 'package:dio/dio.dart';

import '../../core/network/api_client.dart';
import '../../core/network/json.dart';
import '../../core/network/paginated.dart';
import '../models/home.dart';
import '../models/room.dart';

class RoomFilter {
  const RoomFilter({this.query = '', this.gameType, this.teamFormat, this.kind, this.paid, this.status});

  final String query;
  final String? gameType;
  final String? teamFormat;
  final String? kind;
  final bool? paid;
  final String? status;

  RoomFilter copyWith({
    String? query,
    String? Function()? gameType,
    String? Function()? teamFormat,
    bool? Function()? paid,
    String? Function()? status,
  }) => RoomFilter(
    query: query ?? this.query,
    gameType: gameType == null ? this.gameType : gameType(),
    teamFormat: teamFormat == null ? this.teamFormat : teamFormat(),
    kind: kind,
    paid: paid == null ? this.paid : paid(),
    status: status == null ? this.status : status(),
  );

  Map<String, Object?> toQuery() => {
    'q': query.trim(),
    'game_type': gameType,
    'team_format': teamFormat,
    'kind': kind,
    'paid': paid,
    'status': status,
  };

  @override
  bool operator ==(Object other) =>
      other is RoomFilter &&
      other.query == query &&
      other.gameType == gameType &&
      other.teamFormat == teamFormat &&
      other.kind == kind &&
      other.paid == paid &&
      other.status == status;

  @override
  int get hashCode => Object.hash(query, gameType, teamFormat, kind, paid, status);
}

class RoomsRepository {
  RoomsRepository(this._api);

  final ApiClient _api;

  Future<HomeData> home() async => (await _api.get('/home', parse: (d) => HomeData.fromJson(asMap(d)))).data;

  Future<Paginated<Room>> rooms(RoomFilter filter, {required int page, CancelToken? cancelToken}) =>
      _api.page('/rooms', item: Room.fromJson, page: page, query: filter.toQuery(), cancelToken: cancelToken);

  Future<Room> room(String id) async => (await _api.get('/rooms/$id', parse: (d) => Room.fromJson(asMap(d)))).data;

  Future<RoomSlots> slots(String id) async =>
      (await _api.get('/rooms/$id/slots', parse: (d) => RoomSlots.fromJson(asMap(d)))).data;

  Future<List<Room>> myRooms() async =>
      (await _api.get('/me/rooms', parse: (d) => mapList(asMap(d)['items'], Room.fromJson))).data;

  Future<ApiResponse<RegistrationResult>> register(String id, {int? slot, int? seat, required String idempotencyKey}) =>
      _api.post(
        '/rooms/$id/register',
        body: {'slot_number': ?slot, 'seat_number': ?seat},
        idempotencyKey: idempotencyKey,
        parse: (d) => RegistrationResult.fromJson(asMap(d)),
      );

  Future<ApiResponse<int>> leave(String id, {required String idempotencyKey}) =>
      _api.post('/rooms/$id/leave', idempotencyKey: idempotencyKey, parse: (d) => asInt(asMap(d)['refunded_amount']));

  Future<String> moveSeat(String id, {required int slot, required int seat}) async => (await _api.post(
    '/rooms/$id/slots/move',
    body: {'slot_number': slot, 'seat_number': seat},
    parse: (_) {},
  )).message;

  Future<String> registerTeam(
    String id, {
    required String teamId,
    required int slot,
    required String idempotencyKey,
  }) async => (await _api.post(
    '/rooms/$id/team-registrations',
    body: {'team_id': teamId, 'slot_number': slot},
    idempotencyKey: idempotencyKey,
    parse: (_) {},
  )).message;

  Future<ApiResponse<RoomInvitation>> invitePlayer(String id, {String? teamId, required String userId, int? slot}) =>
      _api.post(
        '/rooms/$id/invitations',
        body: {'team_id': ?teamId, 'user_id': userId, 'slot_number': ?slot},
        parse: (d) => RoomInvitation.fromJson(asMap(d)),
      );

  Future<List<RoomInvitation>> sentInvitations(String id) async => (await _api.get(
    '/rooms/$id/invitations',
    parse: (d) => mapList(asMap(d)['items'], RoomInvitation.fromJson),
  )).data;

  Future<List<RoomInvitation>> invitations({bool pendingOnly = true}) async => (await _api.get(
    '/room-invitations',
    query: {'pending': pendingOnly},
    parse: (d) => mapList(asMap(d)['items'], RoomInvitation.fromJson),
  )).data;

  Future<String> acceptInvitation(String id, {required String idempotencyKey}) async =>
      (await _api.post('/room-invitations/$id/accept', idempotencyKey: idempotencyKey, parse: (_) {})).message;

  Future<String> rejectInvitation(String id) async =>
      (await _api.post('/room-invitations/$id/reject', parse: (_) {})).message;

  Future<RoomResult> results(String id) async =>
      (await _api.get('/rooms/$id/results', parse: (d) => RoomResult.fromJson(asMap(d)))).data;
}
