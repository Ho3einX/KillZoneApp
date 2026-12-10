@Tags(['live'])
library;

// Renders the home app bar (rank badge + animated coin balance pill) with fake
// data, no backend needed, at 375 px and at 320 px.
// Run: KZ_SHOT_DIR=build/shots flutter test tool/home_bar_shots_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:killzone/features/home/home_screen.dart';
import 'package:killzone/ui/widgets/glass.dart';
import 'package:material_ui/material_ui.dart';

import '../test/support/fake_adapter.dart';
import '../test/support/home_fixtures.dart';
import '../test/support/rank_fixtures.dart';
import '../test/support/test_app.dart';

final _outDir = Platform.environment['KZ_SHOT_DIR'] ?? 'build/shots';
final _boundary = GlobalKey();

Future<void> _shoot(
  WidgetTester tester,
  String name, {
  double width = 375,
  double height = 420,
  Map<String, Object?>? home,
  int frameMs = 0,
}) async {
  tester.view.physicalSize = Size(width, height) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: '/home',
    routes: [
      GoRoute(
        path: '/home',
        builder: (_, _) => const KzScaffold(body: HomeScreen()),
      ),
    ],
  );
  addTearDown(router.dispose);
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: apiOverrides(FakeAdapter((o) => homeHandler(o, home: home))),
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
  // Animated WebP badges deliver their first frame through a scheduled
  // frame, so awaiting precacheImage alone never completes: let the real
  // decoders run and pump frames in turn until every image has painted.
  for (var i = 0; i < 40; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump(const Duration(milliseconds: 16));
    final pending = find.byType(RawImage).evaluate().where((e) => (e.widget as RawImage).image == null).length;
    if (i > 6 && pending == 0) break;
  }
  // Let the animations advance to a chosen moment of the loop.
  for (var t = 0; t < frameMs; t += 42) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 45)));
    await tester.pump(const Duration(milliseconds: 42));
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

  testWidgets('home bar 375', (tester) => _shoot(tester, 'homebar_375'));
  testWidgets('home bar 375 mid-spin', (tester) => _shoot(tester, 'homebar_375_spin', frameMs: 300));
  testWidgets(
    'home bar 375 gold tier',
    (tester) => _shoot(tester, 'homebar_375_gold', home: homeJson(rank: seedTiersJson()[3], balance: 65000)),
  );
  testWidgets(
    'home bar 320 large balance',
    (tester) => _shoot(tester, 'homebar_320', width: 320, home: homeJson(balance: 1250000000)),
  );
  testWidgets('home bar 320', (tester) => _shoot(tester, 'homebar_320_normal', width: 320));
  testWidgets('home bar 375 no tier', (tester) => _shoot(tester, 'homebar_375_notier', home: homeJson(noRank: true)));
}
