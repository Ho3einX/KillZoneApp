import 'package:dio/dio.dart';

import 'fake_adapter.dart';

/// Backend-free leaderboard data shaped exactly like the documented
/// `/rankings/*` and `/seasons/*` responses.
const kzMyId = '5b0e9c62-7d3f-4a51-8c2e-0f6d2a9b4c11';

const _players = [
  ('a1f3c2d4-1111-4b6e-9a01-000000000001', 'آرمان شکاری', 'avatar_01', 3420),
  ('a1f3c2d4-1111-4b6e-9a01-000000000002', 'ShadowWolf', 'avatar_04', 3185),
  ('a1f3c2d4-1111-4b6e-9a01-000000000003', 'سارا کیانی', 'avatar_02', 2960),
  ('a1f3c2d4-1111-4b6e-9a01-000000000004', 'نیما رستمی', '', 2810),
  (kzMyId, 'پارسا نوری', 'avatar_03', 2655),
  ('a1f3c2d4-1111-4b6e-9a01-000000000006', 'KZ Reaper', 'avatar_02', 2540),
  ('a1f3c2d4-1111-4b6e-9a01-000000000007', 'مهدی', '', 2410),
  ('a1f3c2d4-1111-4b6e-9a01-000000000008', 'علیرضا تهرانی فرد بلندنام', 'avatar_01', 2275),
  ('a1f3c2d4-1111-4b6e-9a01-000000000009', 'Viper', 'avatar_04', 2120),
  ('a1f3c2d4-1111-4b6e-9a01-000000000010', 'رها', 'avatar_03', 2050),
  ('a1f3c2d4-1111-4b6e-9a01-000000000011', 'Ghost_X', 'avatar_01', 2015),
  ('a1f3c2d4-1111-4b6e-9a01-000000000012', 'کیان', 'avatar_02', 2003),
];

Map<String, Object?> tierJson() => {
  'id': 5,
  'name': 'الماس',
  'icon_file_id': null,
  'order': 5,
  'min_score': 2000,
  'max_score': null,
  'leaderboard_size': 30,
};

List<Map<String, Object?>> tierEntries([int count = 12]) => [
  for (final (i, (id, name, avatar, score)) in _players.take(count).indexed)
    {'id': id, 'display_name': name, 'avatar': avatar, 'position': i + 1, 'score': i == 8 ? null : score},
];

Map<String, Object?> seasonJson() => {
  'id': 2,
  'number': 2,
  'name': 'فصل ۲',
  'status': 'archived',
  'starts_at': '2026-09-22T20:30:00Z',
  'ends_at': '2026-11-21T20:30:00Z',
  'archived_at': '2026-11-21T20:30:00Z',
};

List<Map<String, Object?>> seasonEntries() {
  const ranks = ['الماس', 'الماس', 'الماس', 'طلا', 'طلا', 'طلا', 'نقره', 'نقره', 'نقره', 'برنز'];
  return [
    for (final (i, (id, name, avatar, score)) in _players.take(ranks.length).indexed)
      {
        'id': id,
        'display_name': name,
        'avatar': avatar,
        'score': score - i * 180,
        'rank_name': ranks[i],
        'position_in_rank': ranks.sublist(0, i).where((r) => r == ranks[i]).length + 1,
      },
  ];
}

Map<String, Object?> meJson() => {
  'id': kzMyId,
  'email': 'parsa.nouri@gmail.com',
  'codm_uid': '6427689638',
  'codm_username': 'ParsaN',
  'phone': '09126700418',
  'display_name': 'پارسا نوری',
  'avatar': 'avatar_03',
  'status': 'active',
  'status_label': 'فعال',
  'score': 2655,
  'privacy': <String, Object?>{},
  'bank_card': null,
  'joined_at': '2026-10-05T22:52:33Z',
};

/// Routes every leaderboard request to the fixtures above.
ResponseBody leaderboardHandler(RequestOptions o, {int entries = 12}) {
  final p = o.path;
  if (p.endsWith('/rankings/tiers')) {
    return jsonBody(
      200,
      ok({
        'items': [
          {...tierJson(), 'id': 4, 'name': 'طلا', 'order': 4, 'min_score': 1200, 'max_score': 2000},
          tierJson(),
        ],
      }),
    );
  }
  if (p.contains('/rankings/tiers/') && p.endsWith('/leaderboard')) {
    return jsonBody(200, ok({'tier': tierJson(), 'items': tierEntries(entries)}));
  }
  if (p.endsWith('/rankings/me')) {
    return jsonBody(
      200,
      ok({'score': 2655, 'tier': tierJson(), 'position_in_tier': 5, 'next_tier': null, 'points_to_next_tier': null}),
    );
  }
  if (p.endsWith('/seasons/current')) {
    return jsonBody(
      200,
      ok({
        ...seasonJson(),
        'id': 3,
        'number': 3,
        'name': 'فصل ۳',
        'status': 'active',
        'starts_at': '2026-11-21T20:30:00Z',
        'ends_at': '2027-01-20T20:30:00Z',
      }),
    );
  }
  if (p.contains('/seasons/') && p.endsWith('/leaderboard')) {
    final items = seasonEntries();
    return jsonBody(
      200,
      ok({
        'season': seasonJson(),
        'items': items,
        'pagination': {'page': 1, 'per_page': 30, 'total': items.length, 'total_pages': 1},
      }),
    );
  }
  if (p.endsWith('/me')) return jsonBody(200, ok(meJson()));
  return jsonBody(
    200,
    ok({
      'items': <Object?>[],
      'pagination': {'page': 1, 'per_page': 20, 'total': 0, 'total_pages': 1},
    }),
  );
}
