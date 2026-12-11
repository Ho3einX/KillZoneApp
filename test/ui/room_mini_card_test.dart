import 'package:flutter_test/flutter_test.dart';
import 'package:killzone/data/models/room.dart';
import 'package:killzone/ui/icons.dart';
import 'package:killzone/ui/theme.dart';
import 'package:killzone/ui/widgets/room_card.dart';
import 'package:killzone/ui/widgets/chips.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models_test.dart' show roomJson;

Room _room(String format, String label, {String game = 'battle_royale'}) =>
    Room.fromJson({...roomJson(), 'team_format': format, 'team_format_label': label, 'game_type': game});

Future<void> _pump(WidgetTester tester, Room room) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: KzTheme.material(),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              height: 236,
              child: RoomMiniCard(room: room, onOpen: () {}),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  test('KzTeamFormat parses the API team_format values', () {
    expect(KzTeamFormat.parse('solo'), KzTeamFormat.solo);
    expect(KzTeamFormat.parse('DUO'), KzTeamFormat.duo);
    expect(KzTeamFormat.parse('squad'), KzTeamFormat.squad);
    expect(KzTeamFormat.parse('trio'), isNull);
    expect(KzTeamFormat.parse(null), isNull);
    expect([for (final f in KzTeamFormat.values) f.headcount], [1, 2, 4]);
  });

  for (final (format, label, expected) in [
    ('solo', 'انفرادی', KzTeamFormat.solo),
    ('duo', 'دونفره', KzTeamFormat.duo),
    ('squad', 'اسکواد', KzTeamFormat.squad),
  ]) {
    testWidgets('mini card shows the $format icon on its image', (tester) async {
      await _pump(tester, _room(format, label));

      final icons = find.byType(KzTeamFormatIcon);
      expect(icons, findsOneWidget);
      expect(tester.widget<KzTeamFormatIcon>(icons).format, expected);
      expect(find.byKey(ValueKey('room-type-icon-${expected.name}')), findsOneWidget);

      // The icon is overlaid on the image, not placed beside it.
      final image = find.byKey(const ValueKey('room-mini-image'));
      expect(find.descendant(of: image, matching: icons), findsOneWidget);
      final imageRect = tester.getRect(image);
      final iconRect = tester.getRect(icons);
      expect(imageRect.contains(iconRect.topLeft) && imageRect.contains(iconRect.bottomRight), isTrue);

      // The type is announced with its Persian label.
      expect(
        find.ancestor(
          of: icons,
          matching: find.byWidgetPredicate((w) => w is Semantics && w.properties.label == label),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('mini card image has top-only radius and the info panel joins it directly', (tester) async {
    await _pump(tester, _room('solo', 'انفرادی'));

    final clip = tester.widget<ClipRRect>(find.byKey(const ValueKey('room-mini-image')));
    expect(clip.borderRadius, const BorderRadius.vertical(top: Radius.circular(RoomMiniCard.radius)));

    final imageRect = tester.getRect(find.byKey(const ValueKey('room-mini-image')));
    final infoRect = tester.getRect(find.byKey(const ValueKey('room-mini-info')));
    expect(infoRect.top, imageRect.bottom);
    expect(find.byType(ImageFiltered), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('room card image joins its mini-style info panel directly', (tester) async {
    final room = _room('solo', 'انفرادی');
    await tester.pumpWidget(
      MaterialApp(
        theme: KzTheme.material(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: RoomCard(room: room, onOpen: () {}),
          ),
        ),
      ),
    );
    await tester.pump();

    final imageRect = tester.getRect(find.byKey(const ValueKey('room-card-image')));
    final infoRect = tester.getRect(find.byKey(const ValueKey('room-card-info')));
    expect(infoRect.top, imageRect.bottom);
    expect(find.text('ظرفیت'), findsOneWidget);
    expect(find.byType(CapacityBar), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unknown team format renders without a type icon', (tester) async {
    await _pump(tester, _room('trio', ''));
    expect(find.byType(KzTeamFormatIcon), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
