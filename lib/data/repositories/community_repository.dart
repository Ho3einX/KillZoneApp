import '../../core/network/api_client.dart';
import '../../core/network/json.dart';
import '../../core/network/paginated.dart';
import '../models/notification.dart';
import '../models/ranking.dart';
import '../models/ticket.dart';

class RankingsRepository {
  RankingsRepository(this._api);

  final ApiClient _api;

  Future<List<RankTier>> tiers() async =>
      (await _api.get('/rankings/tiers', parse: (d) => mapList(asMap(d)['items'], RankTier.fromJson))).data;

  Future<TierLeaderboard> tierLeaderboard(int tierId) async =>
      (await _api.get('/rankings/tiers/$tierId/leaderboard', parse: (d) => TierLeaderboard.fromJson(asMap(d)))).data;

  Future<MyRank> me() async => (await _api.get('/rankings/me', parse: (d) => MyRank.fromJson(asMap(d)))).data;

  Future<Paginated<ScoreChange>> scoreHistory({required int page}) =>
      _api.page('/rankings/score-history', item: ScoreChange.fromJson, page: page);

  Future<Season> currentSeason() async =>
      (await _api.get('/seasons/current', parse: (d) => Season.fromJson(asMap(d)))).data;

  Future<Paginated<Season>> seasons({required int page}) => _api.page('/seasons', item: Season.fromJson, page: page);

  Future<SeasonLeaderboard> seasonLeaderboard(int seasonId, {required int page}) async => (await _api.get(
    '/seasons/$seasonId/leaderboard',
    query: {'page': page, 'per_page': 30},
    parse: (d) {
      final json = asMap(d);
      final paged = Paginated.fromJson(json, LeaderboardEntry.fromJson);
      return SeasonLeaderboard(
        season: Season.fromJson(asMap(json['season'])),
        items: paged.items,
        hasMore: paged.hasMore,
        page: paged.page,
      );
    },
  )).data;
}

class NotificationsRepository {
  NotificationsRepository(this._api);

  final ApiClient _api;

  Future<Paginated<AppNotification>> list({required int page, bool unreadOnly = false}) => _api.page(
    '/notifications',
    item: AppNotification.fromJson,
    page: page,
    query: {'unread': unreadOnly ? true : null},
  );

  Future<UnreadCount> unreadCount() async =>
      (await _api.get('/notifications/unread-count', parse: (d) => UnreadCount.fromJson(asMap(d)))).data;

  Future<int> markRead(int id) async =>
      (await _api.post('/notifications/$id/read', parse: (d) => asInt(asMap(d)['unread_count']))).data;

  Future<int> markAllRead() async =>
      (await _api.post('/notifications/read-all', parse: (d) => asInt(asMap(d)['unread_count']))).data;
}

class TicketsRepository {
  TicketsRepository(this._api);

  final ApiClient _api;

  Ticket _ticket(Object? d) => Ticket.fromJson(asMap(d));

  Future<List<TicketCategory>> categories() async =>
      (await _api.get('/ticket-categories', parse: (d) => mapList(asMap(d)['items'], TicketCategory.fromJson))).data;

  Future<Paginated<Ticket>> tickets({required int page, String? status}) =>
      _api.page('/tickets', item: Ticket.fromJson, page: page, query: {'status': status});

  Future<Ticket> ticket(String id) async => (await _api.get('/tickets/$id', parse: _ticket)).data;

  Future<ApiResponse<Ticket>> create({
    required int categoryId,
    required String title,
    required String body,
    required List<String> attachments,
    required String idempotencyKey,
  }) => _api.post(
    '/tickets',
    body: {
      'category_id': categoryId,
      'title': title,
      'body': body,
      if (attachments.isNotEmpty) 'attachments': attachments,
    },
    idempotencyKey: idempotencyKey,
    parse: _ticket,
  );

  Future<ApiResponse<Ticket>> reply(String id, {required String body, required List<String> attachments}) => _api.post(
    '/tickets/$id/messages',
    body: {'body': body, if (attachments.isNotEmpty) 'attachments': attachments},
    parse: _ticket,
  );

  Future<ApiResponse<Ticket>> cancel(String id) => _api.post('/tickets/$id/cancel', parse: _ticket);

  Future<ApiResponse<Ticket>> close(String id) => _api.post('/tickets/$id/close', parse: _ticket);
}
