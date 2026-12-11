import '../../core/network/api_client.dart';
import '../../core/network/json.dart';
import '../../core/update/app_update_models.dart';

class AppUpdateRepository {
  AppUpdateRepository(this._api);

  final ApiClient _api;

  /// Public: works before sign-in and during maintenance.
  Future<UpdateCheck> check({required int build, String platform = 'android'}) async => (await _api.get(
    '/app/update',
    query: {'platform': platform, 'build': build},
    authenticated: false,
    parse: (d) => UpdateCheck.fromJson(asMap(d)),
  )).data;
}
