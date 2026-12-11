import 'dart:convert';

import 'package:dio/dio.dart';

import 'fake_adapter.dart';
import 'leaderboard_fixtures.dart';

const _catalog = [
  ('bronze', 'قاب برنزی', false, 2, 'برنز', 100),
  ('silver', 'بال نقره‌ای', false, 3, 'نقره', 400),
  ('gold_crown', 'تاج طلایی', false, 4, 'طلا', 800),
  ('gold_blaze', 'خورشید طلایی', true, 4, 'طلا', 800),
  ('legend_inferno', 'دوزخ', true, 5, 'افسانه', 1400),
  ('legend_aurora', 'شفق نئونی', true, 5, 'افسانه', 1400),
];

/// `GET /me/frames` for a player at tier position [tier] (4 = طلا) with [choice].
Map<String, Object?> framesJson({int tier = 4, String choice = 'auto'}) {
  final unlocked = [
    for (final f in _catalog)
      if (f.$4 <= tier) f.$1,
  ];
  final auto = unlocked.isEmpty ? null : unlocked.last;
  final current = switch (choice) {
    'none' => null,
    'auto' => auto,
    _ => unlocked.contains(choice) ? choice : auto,
  };
  const names = ['جام چوبی', 'برنز', 'نقره', 'طلا', 'افسانه'];
  return {
    'choice': choice,
    'current': current,
    'tier': {
      'order': tier,
      'name': names[tier - 1],
      'min_score': const [0, 100, 400, 800, 1400][tier - 1],
    },
    'unlocked_count': unlocked.length,
    'items': [
      for (final f in _catalog)
        {
          'key': f.$1,
          'name': f.$2,
          'animated': f.$3,
          'unlocked': f.$4 <= tier,
          'unlock_tier': {'order': f.$4, 'name': f.$5, 'min_score': f.$6},
        },
    ],
  };
}

/// Serves `/me/frames`, `PUT /me/frame` (recording each choice in [puts]) and `/me`.
ResponseBody Function(RequestOptions) framesHandler({int tier = 4, String choice = 'auto', List<String>? puts}) {
  var current = choice;
  return (o) {
    final p = o.path;
    if (p.endsWith('/me/frame') && o.method == 'PUT') {
      final body = o.data is String ? jsonDecode(o.data as String) as Map : o.data as Map;
      final next = body['frame'] as String;
      puts?.add(next);
      final data = framesJson(tier: tier);
      final ok0 =
          next == 'auto' ||
          next == 'none' ||
          (data['items'] as List).any((i) => (i as Map)['key'] == next && i['unlocked'] == true);
      if (!ok0) return jsonBody(422, failure('frame_locked', 'این قاب هنوز برای رتبهٔ شما باز نشده است.'));
      current = next;
      return jsonBody(
        200,
        ok(
          framesJson(tier: tier, choice: current),
          message: 'قاب آواتار تغییر کرد.',
        ),
      );
    }
    if (p.endsWith('/me/frames')) return jsonBody(200, ok(framesJson(tier: tier, choice: current)));
    if (p.endsWith('/me')) return jsonBody(200, ok({...meJson(), 'avatar': 'avatar_04'}));
    return jsonBody(404, failure('route_not_found', 'not found'));
  };
}
