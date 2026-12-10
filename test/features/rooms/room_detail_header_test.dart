import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:killzone/data/models/room.dart';
import 'package:killzone/features/rooms/room_detail_screen.dart';
import 'package:killzone/features/rooms/room_providers.dart';
import 'package:killzone/ui/icons.dart';
import 'package:killzone/ui/widgets/room_card.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models_test.dart' show roomJson;
import '../../support/test_app.dart';

Room _room(String format, String label) =>
    Room.fromJson({...roomJson(), 'id': 'room-$format', 'team_format': format, 'team_format_label': label});

Future<void> _pump(WidgetTester tester, Room room, {double width = 375}) async {
  tester.view.physicalSize = Size(width, 812) * 3;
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
    ProviderScope(
      overrides: [roomProvider.overrideWith((ref, id) async => room)],
      child: kzTestApp(router: router),
    ),
  );
  await pumpFor(tester);
}

final _header = find.byKey(const ValueKey('room-detail-header'));

void main() {
  setUpAll(loadKzFonts);

  for (final (format, label, expected) in [
    ('solo', 'انفرادی', KzTeamFormat.solo),
    ('duo', 'دونفره', KzTeamFormat.duo),
    ('squad', 'اسکواد', KzTeamFormat.squad),
  ]) {
    testWidgets('detail header shows the $format icon instead of a type label', (tester) async {
      await _pump(tester, _room(format, label));
      expect(_header, findsOneWidget);

      final icons = find.descendant(of: _header, matching: find.byType(KzTeamFormatIcon));
      expect(icons, findsOneWidget);
      expect(tester.widget<KzTeamFormatIcon>(icons).format, expected);
      expect(find.byKey(ValueKey('room-type-icon-${expected.name}')), findsOneWidget);

      // Scaled-up chip, overlaid on the header image.
      final chip = find.ancestor(of: icons, matching: find.byType(RoomFormatChip));
      expect(tester.getSize(chip), const Size.square(RoomDetailHeader.chipSize));
      final imageRect = tester.getRect(find.byKey(const ValueKey('room-detail-image')));
      final iconRect = tester.getRect(icons);
      expect(imageRect.contains(iconRect.topLeft) && imageRect.contains(iconRect.bottomRight), isTrue);

      // Announced by its Persian label.
      expect(
        find.ancestor(
          of: icons,
          matching: find.byWidgetPredicate((w) => w is Semantics && w.properties.label == label),
        ),
        findsOneWidget,
      );

      // No textual room type anywhere in the header.
      final texts = tester
          .widgetList<Text>(find.descendant(of: _header, matching: find.byType(Text)))
          .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
          .toList();
      expect(texts, isNotEmpty);
      for (final text in texts) {
        expect(text, isNot(matches(RegExp('SOLO|DUO|SQUAD', caseSensitive: false))));
        expect(text, isNot(contains(label)));
      }

      // Same stretched-blur construction as the mini card: image joins the open-top panel directly.
      final clip = tester.widget<ClipRRect>(find.byKey(const ValueKey('room-detail-image')));
      expect(clip.borderRadius, const BorderRadius.vertical(top: Radius.circular(RoomDetailHeader.radius)));
      expect(tester.getRect(find.byKey(const ValueKey('room-detail-info'))).top, imageRect.bottom);
      expect(find.descendant(of: _header, matching: find.byType(ImageFiltered)), findsNWidgets(2));

      // The rest of the header info stays.
      expect(find.descendant(of: _header, matching: find.text('در حال ثبت‌نام')), findsOneWidget);
      expect(find.descendant(of: _header, matching: find.text('هزینهٔ ورود')), findsOneWidget);
      expect(find.descendant(of: _header, matching: find.text('جایزه')), findsOneWidget);
      expect(find.text('لابی و جایگاه‌ها'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('detail header fits a 320 px screen', (tester) async {
    await _pump(tester, _room('squad', 'اسکواد'), width: 320);
    expect(find.byType(RoomFormatChip), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unknown team format renders the header without an icon', (tester) async {
    await _pump(tester, _room('trio', ''));
    expect(find.descendant(of: _header, matching: find.byType(KzTeamFormatIcon)), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
