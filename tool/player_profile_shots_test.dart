@Tags(['live'])
library;

// Renders the own profile and a public player profile (animated rank badges,
// stat icon chips) with fake data, no backend needed.
// Run: KZ_SHOT_DIR=build/shots flutter test tool/player_profile_shots_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:killzone/features/profile/player_profile_screen.dart';
import 'package:killzone/features/profile/profile_screen.dart';
import 'package:killzone/ui/widgets/glass.dart';
import 'package:material_ui/material_ui.dart';

import '../test/support/fake_adapter.dart';
import '../test/support/rank_fixtures.dart';
import '../test/support/test_app.dart';

final _outDir = Platform.environment['KZ_SHOT_DIR'] ?? 'build/shots';
final _boundary = GlobalKey();

ResponseBody _handler(RequestOptions o) {
  if (o.path.contains('/users/') && o.path.endsWith('/profile')) {
    return jsonBody(
      200,
      ok({
        'id': 'p-7',
        'codm_username': 'NightHawk',
        'display_name': 'NightHawk',
        'avatar': 'avatar_skull',
        'codm_uid': '6743125509871',
        'score': 1840,
        'joined_at': '2026-03-02T10:00:00Z',
        'rank': {'id': 4, 'name': 'طلایی', 'order': 4, 'min_score': 1500, 'max_score': 2999},
        'badges': <Object?>[],
        'matches': {
          'completed_matches': 57,
          'recent': [
            {'room_id': 'r1', 'room_name': 'BR Squad — Isolated', 'completed_at': '2026-12-09T18:00:00Z'},
          ],
        },
      }),
    );
  }
  return rankHandler(o);
}

Future<void> _shoot(WidgetTester tester, String name, String location, {double height = 812, double scroll = 0}) async {
  tester.view.physicalSize = Size(375, height) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: location,
    routes: [
      GoRoute(
        path: '/profile',
        builder: (_, _) => const KzScaffold(body: ProfileScreen()),
      ),
      GoRoute(
        path: '/player/:id',
        builder: (_, s) => PlayerProfileScreen(userId: s.pathParameters['id']!),
      ),
    ],
  );
  addTearDown(router.dispose);
  final container = ProviderContainer(retry: (_, _) => null, overrides: apiOverrides(FakeAdapter(_handler)));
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
  if (scroll != 0) {
    await tester.drag(find.byType(Scrollable).first, Offset(0, -scroll));
    await pumpFor(tester);
  }
  // Animated WebP badges deliver their first frame through a scheduled
  // frame, so awaiting precacheImage alone never completes: let the real
  // decoders run and pump frames in turn until every image has painted.
  for (var i = 0; i < 40; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump(const Duration(milliseconds: 16));
    final pending = find.byType(RawImage).evaluate().where((e) => (e.widget as RawImage).image == null).length;
    if (i > 6 && pending == 0) break;
  }
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_boundary));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 3);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_outDir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
  expect(tester.takeException(), isNull);
  // Stop animated badges so no frame timer outlives the test.
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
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

  testWidgets('own profile', (tester) => _shoot(tester, 'profile_stats', '/profile', height: 1240));
  testWidgets('public player profile', (tester) => _shoot(tester, 'player_profile', '/player/p-7'));
}
