@Tags(['live'])
library;

// Renders the leaderboard (tier podium + rows) and the archived season board
// with fake data, no backend needed.
// Run: flutter test tool/leaderboard_shots_test.dart  (writes PNGs to $KZ_SHOT_DIR, default build/shots)
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:killzone/features/leaderboard/leaderboard_screen.dart';
import 'package:killzone/features/leaderboard/season_leaderboard_screen.dart';
import 'package:killzone/ui/widgets/glass.dart';
import 'package:material_ui/material_ui.dart';

import '../test/support/fake_adapter.dart';
import '../test/support/leaderboard_fixtures.dart';
import '../test/support/test_app.dart';

final _outDir = Platform.environment['KZ_SHOT_DIR'] ?? 'build/shots';
final _boundary = GlobalKey();

Future<void> _shoot(WidgetTester tester, String name, String location, {int entries = 12, double height = 812}) async {
  tester.view.physicalSize = Size(375, height) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: location,
    routes: [
      GoRoute(
        path: '/leaderboard',
        builder: (_, _) => const KzScaffold(body: LeaderboardScreen()),
      ),
      GoRoute(
        path: '/season/:id',
        builder: (_, s) => SeasonLeaderboardScreen(seasonId: int.parse(s.pathParameters['id']!)),
      ),
    ],
  );
  addTearDown(router.dispose);
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: apiOverrides(FakeAdapter((o) => leaderboardHandler(o, entries: entries))),
  );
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
  await tester.runAsync(() async {
    final context = tester.element(find.byKey(_boundary));
    await precacheImage(const AssetImage('assets/images/background/pattern.webp'), context);
    for (final element in find.byType(Image).evaluate()) {
      await precacheImage((element.widget as Image).image, element);
    }
  });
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

  testWidgets('tier', (tester) => _shoot(tester, 'leaderboard_tier', '/leaderboard'));
  testWidgets('tier full', (tester) => _shoot(tester, 'leaderboard_tier_full', '/leaderboard', height: 1560));
  testWidgets('two players', (tester) => _shoot(tester, 'leaderboard_two', '/leaderboard', entries: 2));
  testWidgets('one player', (tester) => _shoot(tester, 'leaderboard_one', '/leaderboard', entries: 1));
  testWidgets('season', (tester) => _shoot(tester, 'leaderboard_season', '/season/2'));
}
