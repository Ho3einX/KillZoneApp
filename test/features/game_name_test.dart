import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:killzone/data/models/room.dart';
import 'package:killzone/data/models/user.dart';
import 'package:killzone/features/profile/edit_profile_screen.dart';
import 'package:killzone/features/profile/profile_providers.dart';
import 'package:killzone/features/rooms/room_detail_screen.dart';
import 'package:killzone/features/rooms/room_providers.dart';
import 'package:killzone/ui/player_name_text.dart';
import 'package:killzone/ui/widgets/buttons.dart';
import 'package:killzone/ui/widgets/media.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models_test.dart' show roomJson;
import '../support/fake_adapter.dart';
import '../support/test_app.dart';

Map<String, Object?> _meJson({String username = 'Ghost'}) => {
  'id': '9d6f3a1e-2b4c-4d8e-9f00-1a2b3c4d5e6f',
  'email': 'me@example.com',
  'codm_uid': '6789012345',
  'codm_username': username,
  'phone': '09123456789',
  'display_name': 'گوست',
  'avatar': 'avatar_02',
  'status': 'active',
  'status_label': 'فعال',
  'score': 0,
  'privacy': <String, Object?>{},
  'bank_card': null,
};

Future<void> _pumpRoomDetail(WidgetTester tester, Room room) async {
  tester.view.physicalSize = const Size(375, 812) * 3;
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
      overrides: [
        roomProvider.overrideWith((ref, id) async => room),
        meProvider.overrideWith((ref) async => Me.fromJson(_meJson())),
      ],
      child: kzTestApp(router: router),
    ),
  );
  await pumpFor(tester);
}

void main() {
  setUpAll(loadKzFonts);

  testWidgets('edit profile has no display-name field and never sends display_name', (tester) async {
    final writes = <RequestOptions>[];
    await pumpRoutes(
      tester,
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Text('home'),
          routes: [GoRoute(path: 'edit', builder: (_, _) => const EditProfileScreen())],
        ),
      ],
      initialLocation: '/edit',
      overrides: apiOverrides(
        AsyncFakeAdapter((o) async {
          if (o.method != 'GET') writes.add(o);
          if (o.path.endsWith('/me')) {
            return jsonBody(200, ok(_meJson(username: o.method == 'PATCH' ? 'Ghost_2' : 'Ghost')));
          }
          return jsonBody(200, ok(<String, Object?>{}));
        }),
      ),
    );
    await pumpFor(tester, frames: 20);

    expect(find.text('نام نمایشی'), findsNothing);
    expect(find.text('گوست'), findsNothing);
    expect(find.text(GameNameText.label), findsOneWidget);
    final fields = find.byType(EditableText);
    expect(fields, findsNWidgets(2));
    expect(tester.widget<EditableText>(fields.first).controller.text, 'Ghost');

    await tester.enterText(fields.first, 'Ghost_2');
    await pumpFor(tester);
    await tester.tap(find.widgetWithText(KzButton, 'ذخیرهٔ تغییرات'));
    await pumpFor(tester, frames: 20);

    expect(writes.single.method, 'PATCH');
    expect(writes.single.data, {'codm_username': 'Ghost_2'});
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('joining a room names me by my in-game name in the confirmation and the joined state', (tester) async {
    final open = Room.fromJson({...roomJson(), 'slot_size': 1, 'team_format': 'solo', 'is_free': true});
    await _pumpRoomDetail(tester, open);
    await tester.tap(find.widgetWithText(KzButton, 'ثبت‌نام سریع (رایگان)'));
    await pumpFor(tester, frames: 20);
    expect(find.textContaining(GameNameText.joinAs('Ghost')), findsOneWidget);
    expect(find.textContaining('گوست'), findsNothing);

    final joined = Room.fromJson(
      roomJson(
        registration: {
          'status': 'registered',
          'status_label': 'ثبت‌نام‌شده',
          'entry_fee_paid': 30000,
          'slot_number': 3,
          'seat_number': 2,
        },
      ),
    );
    await tester.pumpWidget(const SizedBox());
    await _pumpRoomDetail(tester, joined);
    final row = find.byKey(const ValueKey('joined-game-name'));
    expect(row, findsOneWidget);
    expect(find.descendant(of: row, matching: find.text('Ghost')), findsOneWidget);
    expect(find.descendant(of: row, matching: find.text(GameNameText.label)), findsOneWidget);
    expect(find.textContaining('گوست'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a bare avatar has no frame or border and falls back to initials', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.rtl,
        child: Column(
          children: [
            BareAvatar(key: ValueKey('art'), avatarKey: 'avatar_02', name: 'Ghost', size: 40),
            BareAvatar(key: ValueKey('none'), avatarKey: '', name: 'Ghost', size: 40, radius: 6),
          ],
        ),
      ),
    );
    final art = find.byKey(const ValueKey('art'));
    final none = find.byKey(const ValueKey('none'));
    expect(find.descendant(of: art, matching: find.byType(ClipOval)), findsOneWidget);
    expect(find.descendant(of: none, matching: find.byType(ClipRRect)), findsOneWidget);
    expect(find.descendant(of: none, matching: find.text('G')), findsOneWidget);
    final images = tester.widgetList<Image>(find.byType(Image)).map((i) => i.image.toString());
    expect(images.where((s) => s.contains('frame')), isEmpty);
    final boxes = tester.widgetList(find.byWidgetPredicate((w) => w is Container || w is DecoratedBox));
    for (final w in boxes) {
      final d = w is Container ? w.decoration : (w as DecoratedBox).decoration;
      expect(d is BoxDecoration && (d.border != null || d.boxShadow != null), isFalse);
    }
  });
}
