@Tags(['live'])
library;

// Renders the Room Details screen (backend-free) for solo, duo and squad rooms.
// Run: flutter test tool/room_detail_shots_test.dart  (writes PNGs to $KZ_SHOT_DIR, default build/shots)
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:killzone/data/models/room.dart';
import 'package:killzone/features/rooms/room_detail_screen.dart';
import 'package:killzone/features/rooms/room_providers.dart';
import 'package:material_ui/material_ui.dart';

import '../test/data/models_test.dart' show roomJson;
import '../test/support/test_app.dart';

final _outDir = Platform.environment['KZ_SHOT_DIR'] ?? 'build/shots';
final _boundary = GlobalKey();

Room _room(String format, String label, String game, String gameLabel, {bool free = false}) => Room.fromJson({
  ...roomJson(),
  'id': 'room-$format',
  'team_format': format,
  'team_format_label': label,
  'game_type': game,
  'game_type_label': gameLabel,
  'is_free': free,
  'entry_fee': free ? 0 : 30000,
});

Future<void> _shoot(WidgetTester tester, String name, Room room, {double width = 375}) async {
  tester.view.physicalSize = Size(width, 760) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: '/room',
    routes: [
      GoRoute(
        path: '/room',
        builder: (_, _) => RoomDetailScreen(roomId: room.id),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _boundary,
      child: ProviderScope(
        overrides: [roomProvider.overrideWith((ref, id) async => room)],
        child: kzTestApp(router: router),
      ),
    ),
  );
  await pumpFor(tester);
  await tester.runAsync(() async {
    final context = tester.element(find.byType(RoomDetailScreen));
    await precacheImage(const AssetImage('assets/images/background/pattern.webp'), context);
    for (final element in find.byType(Image).evaluate()) {
      await precacheImage((element.widget as Image).image, element);
    }
  });
  await tester.pump(const Duration(milliseconds: 300));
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
  });

  final solo = _room('solo', 'انفرادی', 'battle_royale', 'بتل رویال');
  final duo = _room('duo', 'دونفره', 'multiplayer', 'مولتی پلیر', free: true);
  final squad = _room('squad', 'اسکواد', 'battle_royale', 'بتل رویال');

  testWidgets('solo', (tester) => _shoot(tester, 'roomdetail_solo', solo));
  testWidgets('duo', (tester) => _shoot(tester, 'roomdetail_duo', duo));
  testWidgets('squad', (tester) => _shoot(tester, 'roomdetail_squad', squad));
  testWidgets('squad 320', (tester) => _shoot(tester, 'roomdetail_squad_320', squad, width: 320));
}
