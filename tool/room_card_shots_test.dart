@Tags(['live'])
library;

// Renders the home-screen room mini card for solo, duo and squad rooms.
// Run: flutter test tool/room_card_shots_test.dart  (writes PNGs to $KZ_SHOT_DIR, default build/shots)
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:killzone/data/models/room.dart';
import 'package:killzone/ui/theme.dart';
import 'package:killzone/ui/widgets/glass.dart';
import 'package:killzone/ui/widgets/room_card.dart';
import 'package:material_ui/material_ui.dart';

import '../test/data/models_test.dart' show roomJson;
import '../test/support/test_app.dart';

final _outDir = Platform.environment['KZ_SHOT_DIR'] ?? 'build/shots';
final _boundary = GlobalKey();

Room _room(String format, String label, String game, String gameLabel, {bool free = false}) => Room.fromJson({
  ...roomJson(),
  'team_format': format,
  'team_format_label': label,
  'game_type': game,
  'game_type_label': gameLabel,
  'is_free': free,
});

Future<void> _shoot(WidgetTester tester, String name, List<Room> rooms, {double width = 200}) async {
  tester.view.physicalSize = Size(width, 268) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _boundary,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: KzTheme.material(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: KzBackdrop(
            child: Material(
              type: MaterialType.transparency,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (i, room) in rooms.indexed) ...[
                      if (i > 0) const SizedBox(width: 10),
                      SizedBox(
                        height: 236,
                        child: RoomMiniCard(room: room, onOpen: () {}),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.runAsync(() async {
    final context = tester.element(find.byKey(_boundary));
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

  testWidgets('solo', (tester) => _shoot(tester, 'minicard_solo', [solo]));
  testWidgets('duo', (tester) => _shoot(tester, 'minicard_duo', [duo]));
  testWidgets('squad', (tester) => _shoot(tester, 'minicard_squad', [squad]));
  testWidgets('strip', (tester) => _shoot(tester, 'minicard_strip', [solo, duo, squad], width: 520));
}
