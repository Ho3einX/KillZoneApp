@Tags(['live'])
library;

// Renders the in-game-name screens with fake data, no backend needed: the room
// lobby (participants on bare avatars), the tier leaderboard and the home bar.
// Run: flutter test tool/ign_shots_test.dart  (writes PNGs to $KZ_SHOT_DIR, default build/shots)
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:killzone/features/home/home_screen.dart';
import 'package:killzone/features/leaderboard/leaderboard_screen.dart';
import 'package:killzone/features/rooms/lobby_screen.dart';
import 'package:killzone/ui/widgets/glass.dart';
import 'package:material_ui/material_ui.dart';

import '../test/support/fake_adapter.dart';
import '../test/support/home_fixtures.dart';
import '../test/support/leaderboard_fixtures.dart';
import '../test/support/test_app.dart';

final _outDir = Platform.environment['KZ_SHOT_DIR'] ?? 'build/shots';
final _boundary = GlobalKey();

const _roomId = '6f1d2c3b-4a59-4e8d-9c7b-1a2b3c4d5e6f';

Map<String, Object?> _player(String id, String name, String avatar) => {
  'id': id,
  'display_name': name,
  'avatar': avatar,
};

Map<String, Object?> _seat(int n, [Map<String, Object?>? player]) => {
  'seat_number': n,
  'occupied': player != null,
  'player': player,
  'registered_with_team': null,
};

Map<String, Object?> _room() => {
  'id': _roomId,
  'display_name': 'Multiplayer | 202',
  'code': 202,
  'kind': 'room',
  'kind_label': 'اتاق',
  'game_type': 'multiplayer',
  'game_type_label': 'مولتی‌پلیر',
  'team_format': 'squad',
  'team_format_label': 'اسکواد',
  'player_capacity': 10,
  'slot_size': 5,
  'slot_count': 2,
  'registered_count': 7,
  'free_seats': 3,
  'is_free': true,
  'entry_fee': 0,
  'platform_fee_bps': 0,
  'refund_policy': {'cancel_refund_bps': 10000, 'leave_allowed': true, 'leave_refund_bps': 10000},
  'payout_model': 'none',
  'payout_model_label': 'بدون جایزه',
  'payout_config': <String, Object?>{},
  'projection': {'is_estimate': true, 'rows': <Object?>[]},
  'start_mode': 'manual',
  'status': 'open',
  'status_label': 'در حال ثبت‌نام',
  'created_at': 'Sun 2026-12-06 1:30 PM (UTC+03:30)',
  'my_registration': {
    'status': 'registered',
    'status_label': 'ثبت‌نام‌شده',
    'entry_fee_paid': 0,
    'slot_number': 1,
    'seat_number': 1,
  },
};

ResponseBody _lobbyHandler(RequestOptions o) {
  final p = o.path;
  if (p.endsWith('/rooms/$_roomId')) return jsonBody(200, ok(_room()));
  if (p.endsWith('/slots')) {
    return jsonBody(
      200,
      ok({
        'room_id': _roomId,
        'movement_locked': false,
        'slots': [
          {
            'slot_number': 1,
            'pending_invitations': 0,
            'seats': [
              // The seats payload has no codm_username: my seat shows my profile's.
              _seat(1, _player(kzMyId, 'پارسا نوری', 'avatar_03')),
              _seat(2, _player('a2', 'ImRezAYT', 'avatar_02')),
              _seat(3, _player('a3', 'MissJis', '')),
              _seat(4, _player('a4', 'SL | SILVER', 'avatar_04')),
              _seat(5),
            ],
          },
          {
            'slot_number': 2,
            'pending_invitations': 0,
            'seats': [
              _seat(1, _player('b1', 'KZ Reaper', 'avatar_01')),
              _seat(2, _player('b2', 'Viper', 'avatar_04')),
              _seat(3, _player('b3', 'Ghost_X', 'avatar_02')),
              _seat(4),
              _seat(5),
            ],
          },
        ],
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

Future<void> _shoot(
  WidgetTester tester,
  String name, {
  required String location,
  required GoRoute route,
  required ResponseBody Function(RequestOptions) handler,
  double height = 812,
}) async {
  tester.view.physicalSize = Size(375, height) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final router = GoRouter(initialLocation: location, routes: [route]);
  addTearDown(router.dispose);
  final container = ProviderContainer(retry: (_, _) => null, overrides: apiOverrides(FakeAdapter(handler)));
  addTearDown(container.dispose);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _boundary,
      child: UncontrolledProviderScope(
        container: container,
        child: kzTestApp(router: router),
      ),
    ),
  );
  await pumpFor(tester);
  for (var i = 0; i < 40; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump(const Duration(milliseconds: 16));
    final pending = find.byType(RawImage).evaluate().where((e) => (e.widget as RawImage).image == null).length;
    if (i > 6 && pending == 0) break;
  }
  await pumpFor(tester);
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_boundary));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 3);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_outDir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
  expect(tester.takeException(), isNull);
}

void main() {
  setUpAll(() async {
    await loadKzFonts();
    final icons = FontLoader('packages/cupertino_icons/CupertinoIcons')
      ..addFont(rootBundle.load('packages/cupertino_icons/assets/CupertinoIcons.ttf'));
    await icons.load();
    final lucide = FontLoader('packages/forui_lucide/ForuiLucideIcons')
      ..addFont(rootBundle.load('packages/forui_lucide/assets/lucide.ttf'));
    await lucide.load();
  });

  testWidgets(
    'room',
    (tester) => _shoot(
      tester,
      'ign_room',
      location: '/lobby',
      route: GoRoute(
        path: '/lobby',
        builder: (_, _) => const LobbyScreen(roomId: _roomId),
      ),
      handler: _lobbyHandler,
      height: 1100,
    ),
  );
  testWidgets(
    'leaderboard',
    (tester) => _shoot(
      tester,
      'ign_leaderboard',
      location: '/leaderboard',
      route: GoRoute(
        path: '/leaderboard',
        builder: (_, _) => const KzScaffold(body: LeaderboardScreen()),
      ),
      handler: (o) => leaderboardHandler(o),
      height: 1100,
    ),
  );
  testWidgets(
    'home',
    (tester) => _shoot(
      tester,
      'ign_home',
      location: '/home',
      route: GoRoute(
        path: '/home',
        builder: (_, _) => const KzScaffold(body: HomeScreen()),
      ),
      handler: (o) => homeHandler(o),
    ),
  );
}
