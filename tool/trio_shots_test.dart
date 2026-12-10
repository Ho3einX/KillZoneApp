@Tags(['live'])
library;

// Renders, with fake data and no backend: the support image viewer (normal
// and zoomed), the wallet screen with its animated coin, the borderless
// «رتبهٔ من» card and the home app bar hanging from the top, at 375 px (and
// the home bar at 320 px too).
// Run: KZ_SHOT_DIR=build/shots flutter test tool/trio_shots_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:killzone/features/home/home_screen.dart';
import 'package:killzone/features/ranks/rank_widgets.dart';
import 'package:killzone/features/wallet/wallet_screen.dart';
import 'package:killzone/ui/widgets/glass.dart';
import 'package:killzone/ui/widgets/image_viewer.dart';
import 'package:material_ui/material_ui.dart';

import '../test/support/fake_adapter.dart';
import '../test/support/rank_fixtures.dart';
import '../test/support/test_app.dart';
import '../test/support/trio_fixtures.dart';

final _outDir = Platform.environment['KZ_SHOT_DIR'] ?? 'build/shots';
final _boundary = GlobalKey();

Future<void> _shoot(
  WidgetTester tester,
  String name, {
  required Widget Function() page,
  required ResponseBody Function(RequestOptions o) handler,
  double width = 375,
  double height = 812,
  double statusBar = 0,
  Future<void> Function()? before,
}) async {
  tester.view.physicalSize = Size(width, height) * 3;
  tester.view.devicePixelRatio = 3;
  tester.view.padding = FakeViewPadding(top: statusBar * 3);
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: '/s',
    routes: [GoRoute(path: '/s', builder: (_, _) => page())],
  );
  addTearDown(router.dispose);
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: apiOverrides(FakeAdapter(handler), store: signedInStore()),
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
  Future<void> settleImages() async {
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 16));
      final pending = find.byType(RawImage).evaluate().where((e) => (e.widget as RawImage).image == null).length;
      if (i > 6 && pending == 0) break;
    }
  }

  await settleImages();
  if (before != null) {
    await before();
    await settleImages();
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
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

const _viewerImages = [
  KzViewerImage(image: AssetImage('assets/images/banners/br_gold.webp')),
  KzViewerImage(image: AssetImage('assets/images/banners/mp_desert.webp')),
  KzViewerImage(image: AssetImage('assets/images/banners/br_purple.webp')),
  KzViewerImage(image: AssetImage('assets/images/banners/mp_skull.webp')),
  KzViewerImage(image: AssetImage('assets/images/banners/br_blue.webp')),
];

Widget _viewer() => const KzImageViewer(images: _viewerImages, initialIndex: 1);

Widget _homeShell() => const KzBackdrop(
  child: Scaffold(backgroundColor: Colors.transparent, body: HomeScreen()),
);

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
    'viewer normal',
    (tester) => _shoot(tester, 'trio_viewer_normal', page: _viewer, handler: ticketHandler, statusBar: 44),
  );
  testWidgets(
    'viewer zoomed',
    (tester) => _shoot(
      tester,
      'trio_viewer_zoomed',
      page: _viewer,
      handler: ticketHandler,
      statusBar: 44,
      before: () async {
        final at = tester.getCenter(find.byKey(KzImageViewer.pagesKey)) + const Offset(60, -20);
        await tester.tapAt(at);
        await tester.pump(const Duration(milliseconds: 60));
        await tester.tapAt(at);
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 40));
        }
      },
    ),
  );
  testWidgets(
    'wallet',
    (tester) => _shoot(
      tester,
      'trio_wallet',
      page: () => const KzScaffold(body: WalletScreen()),
      handler: walletHandler,
    ),
  );
  testWidgets(
    'profile rank card',
    (tester) => _shoot(
      tester,
      'trio_profile_rank',
      height: 640,
      page: () => const KzScaffold(
        body: SingleChildScrollView(padding: EdgeInsets.all(16), child: ProfileRankSection()),
      ),
      handler: rankHandler,
    ),
  );
  for (final width in [375.0, 320.0]) {
    testWidgets(
      'home bar ${width.toInt()}',
      (tester) => _shoot(
        tester,
        'trio_homebar_${width.toInt()}',
        width: width,
        height: 460,
        statusBar: 44,
        page: _homeShell,
        handler: _homeHandler,
      ),
    );
  }
}

ResponseBody _homeHandler(RequestOptions o) {
  if (o.path.endsWith('/home')) return jsonBody(200, ok(homeWithBannersJson()));
  return rankHandler(o);
}
