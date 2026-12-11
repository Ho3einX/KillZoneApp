import '../../core/network/api_client.dart';
import '../../core/network/json.dart';
import '../models/avatar_frame.dart';
import '../models/misc.dart';
import '../models/ranking.dart';
import '../models/user.dart';

class ProfileRepository {
  ProfileRepository(this._api);

  final ApiClient _api;

  Future<Me> me() async => (await _api.get('/me', parse: (d) => Me.fromJson(asMap(d)))).data;

  Future<ApiResponse<Me>> update({String? codmUsername, String? phone}) =>
      _api.patch('/me', body: {'codm_username': ?codmUsername, 'phone': ?phone}, parse: (d) => Me.fromJson(asMap(d)));

  Future<ApiResponse<Me>> setAvatar(String avatar) =>
      _api.put('/me/avatar', body: {'avatar': avatar}, parse: (d) => Me.fromJson(asMap(d)));

  Future<AvatarFrames> frames() async =>
      (await _api.get('/me/frames', parse: (d) => AvatarFrames.fromJson(asMap(d)))).data;

  /// [frame] is `auto`, `none` or a frame key the player's rank unlocks.
  Future<ApiResponse<AvatarFrames>> setFrame(String frame) =>
      _api.put('/me/frame', body: {'frame': frame}, parse: (d) => AvatarFrames.fromJson(asMap(d)));

  Future<ApiResponse<Privacy>> setPrivacy(Privacy privacy) =>
      _api.put('/me/privacy', body: privacy.toJson(), parse: (d) => Privacy.fromJson(asMap(d)));

  Future<List<Restriction>> restrictions() async =>
      (await _api.get('/me/restrictions', parse: (d) => mapList(asMap(d)['items'], Restriction.fromJson))).data;

  Future<PublicProfile> publicProfile(String userId) async =>
      (await _api.get('/users/$userId/profile', parse: (d) => PublicProfile.fromJson(asMap(d)))).data;

  Future<List<Badge>> myBadges() async =>
      (await _api.get('/me/badges', parse: (d) => mapList(asMap(d)['items'], Badge.fromJson))).data;

  Future<MyRank> myRank() async => (await _api.get('/rankings/me', parse: (d) => MyRank.fromJson(asMap(d)))).data;

  Future<SessionList> sessions() async =>
      (await _api.get('/sessions', parse: (d) => SessionList.fromJson(asMap(d)))).data;

  Future<String> revokeSession(String id) async => (await _api.delete('/sessions/$id', parse: (_) {})).message;

  Future<String> revokeOtherSessions() async => (await _api.post('/sessions/revoke-others', parse: (_) {})).message;
}
