import '../../core/network/api_client.dart';
import '../../core/network/json.dart';
import '../models/team.dart';

class TeamsRepository {
  TeamsRepository(this._api);

  final ApiClient _api;

  Team _team(Object? d) => Team.fromJson(asMap(d));

  Future<List<Team>> myTeams() async =>
      (await _api.get('/teams', parse: (d) => mapList(asMap(d)['items'], Team.fromJson))).data;

  Future<Team> team(String id) async => (await _api.get('/teams/$id', parse: _team)).data;

  Future<ApiResponse<Team>> create({required String name, required int size}) =>
      _api.post('/teams', body: {'name': name, 'size': size}, parse: _team);

  Future<String> join(String inviteCode) async =>
      (await _api.post('/teams/join', body: {'invite_code': inviteCode}, parse: (_) {})).message;

  Future<String> delete(String id, String confirmName) async =>
      (await _api.delete('/teams/$id', body: {'confirm_name': confirmName}, parse: (_) {})).message;

  Future<List<TeamRequest>> joinRequests(String id) async => (await _api.get(
    '/teams/$id/join-requests',
    parse: (d) => mapList(asMap(d)['items'], TeamRequest.fromJson),
  )).data;

  Future<ApiResponse<Team>> approveJoin(String id, int requestId) =>
      _api.post('/teams/$id/join-requests/$requestId/approve', parse: _team);

  Future<ApiResponse<Team>> rejectJoin(String id, int requestId) =>
      _api.post('/teams/$id/join-requests/$requestId/reject', parse: _team);

  Future<ApiResponse<Team>> regenerateInviteCode(String id) =>
      _api.post('/teams/$id/invite-code/regenerate', parse: _team);

  Future<ApiResponse<Team>> transferLeader(String id, String userId) =>
      _api.post('/teams/$id/transfer-leader', body: {'user_id': userId}, parse: _team);

  Future<ApiResponse<Team>> removeMember(String id, String userId) =>
      _api.delete('/teams/$id/members/$userId', parse: _team);

  Future<String> leave(String id) async => (await _api.post('/teams/$id/leave', parse: (_) {})).message;

  Future<List<TeamRequest>> leaveRequests(String id) async => (await _api.get(
    '/teams/$id/leave-requests',
    parse: (d) => mapList(asMap(d)['items'], TeamRequest.fromJson),
  )).data;

  Future<String> approveLeave(String id, int requestId) async =>
      (await _api.post('/teams/$id/leave-requests/$requestId/approve', parse: (_) {})).message;

  Future<String> rejectLeave(String id, int requestId) async =>
      (await _api.post('/teams/$id/leave-requests/$requestId/reject', parse: (_) {})).message;
}
