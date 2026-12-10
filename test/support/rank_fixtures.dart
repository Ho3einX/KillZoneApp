import 'package:dio/dio.dart';

import 'fake_adapter.dart';
import 'leaderboard_fixtures.dart';

/// The backend seed tiers (`database/seeds/002_rankings_seasons.php`), shaped
/// like `GET /rankings/tiers` items.
List<Map<String, Object?>> seedTiersJson() => [
  for (final (i, (name, min, max)) in const [
    ('جام چوبی', 0, 100),
    ('برنز', 100, 400),
    ('نقره', 400, 800),
    ('طلا', 800, 1400),
    ('افسانه', 1400, null),
  ].indexed)
    {
      'id': i + 1,
      'name': name,
      'icon_file_id': null,
      'order': i + 1,
      'min_score': min,
      'max_score': max,
      'leaderboard_size': 30,
    },
];

/// `GET /rankings/me` for a silver player 180 points short of gold. As in the
/// API docs, `next_tier` carries no `order`.
Map<String, Object?> silverMeJson() => {
  'score': 620,
  'tier': seedTiersJson()[2],
  'position_in_tier': 7,
  'next_tier': {'id': 4, 'name': 'طلا', 'min_score': 800, 'max_score': 1400},
  'points_to_next_tier': 180,
};

/// Routes rank requests to the fixtures; [moduleOff] answers rankings calls
/// with `503 module_disabled` like the backend's ModuleMiddleware.
ResponseBody rankHandler(RequestOptions o, {bool moduleOff = false, List<Map<String, Object?>>? tiers}) {
  final p = o.path;
  if (p.contains('/rankings/') && moduleOff) {
    return jsonBody(503, failure('module_disabled', 'این بخش در حال حاضر غیرفعال است.'));
  }
  if (p.endsWith('/rankings/tiers')) return jsonBody(200, ok({'items': tiers ?? seedTiersJson()}));
  if (p.endsWith('/rankings/me')) return jsonBody(200, ok(silverMeJson()));
  if (p.endsWith('/me')) return jsonBody(200, ok({...meJson(), 'score': 620}));
  return jsonBody(
    200,
    ok({
      'items': <Object?>[],
      'pagination': {'page': 1, 'per_page': 20, 'total': 0, 'total_pages': 1},
    }),
  );
}
