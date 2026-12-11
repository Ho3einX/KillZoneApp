import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:killzone/features/rooms/br_slot_grid.dart';
import 'package:killzone/features/rooms/lobby_screen.dart';
import 'package:killzone/features/rooms/slot_teams_view.dart';
import 'package:killzone/ui/widgets/buttons.dart';
import 'package:killzone/ui/widgets/media.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_adapter.dart';
import '../support/test_app.dart';

const _roomId = '6f1d2c3b-4a59-4e8d-9c7b-1a2b3c4d5e6f';
const _meId = '9d6f3a1e-2b4c-4d8e-9f00-1a2b3c4d5e6f';

Map<String, Object?> _player(String id, String name) => {'id': id, 'display_name': name, 'avatar': 'avatar_01'};

Map<String, Object?> _seat(int n, [Map<String, Object?>? player]) => {
  'seat_number': n,
  'occupied': player != null,
  'player': player,
  'registered_with_team': null,
};

Map<String, Object?> _room({
  required String format,
  required int slotSize,
  required int slotCount,
  int registered = 0,
  String game = 'multiplayer',
}) => {
  'id': _roomId,
  'display_name': 'Multiplayer | 202',
  'code': 202,
  'kind': 'room',
  'kind_label': 'اتاق',
  'game_type': game,
  'game_type_label': 'مولتی‌پلیر',
  'team_format': format,
  'team_format_label': format,
  'player_capacity': slotSize * slotCount,
  'slot_size': slotSize,
  'slot_count': slotCount,
  'registered_count': registered,
  'free_seats': slotSize * slotCount - registered,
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
  'my_registration': null,
};

Map<String, Object?> _me() => {
  'id': _meId,
  'email': 'me@example.com',
  'codm_uid': '6977736820432306177',
  'codm_username': 'Solo',
  'phone': '09123456789',
  'display_name': 'Solo Player',
  'avatar': 'avatar_01',
  'status': 'active',
  'status_label': 'فعال',
  'score': 0,
  'privacy': <String, Object?>{},
  'bank_card': null,
};

class _Backend {
  _Backend({required this.room, required this.slots});

  final Map<String, Object?> room;
  final List<Map<String, Object?>> slots;
  final List<RequestOptions> writes = [];

  Future<ResponseBody> handle(RequestOptions o) async {
    final path = o.path;
    if (o.method != 'GET') writes.add(o);
    if (o.method == 'GET' && path.endsWith('/rooms/$_roomId')) return jsonBody(200, ok(room));
    if (path.endsWith('/slots')) {
      return jsonBody(200, ok({'room_id': _roomId, 'movement_locked': false, 'slots': slots}));
    }
    if (path.endsWith('/me')) return jsonBody(200, ok(_me()));
    if (path.endsWith('/teams')) return jsonBody(200, ok({'items': <Object?>[]}));
    if (path.endsWith('/register')) {
      return jsonBody(
        201,
        ok({
          'registration_id': 1,
          'status': 'registered',
          'entry_fee_paid': 0,
          'slot_number': 1,
          'seat_number': 3,
        }, message: 'ثبت‌نام شد.'),
      );
    }
    return jsonBody(200, ok({'items': <Object?>[]}));
  }
}

Future<_Backend> _pumpLobby(WidgetTester tester, _Backend backend, {Size size = const Size(375, 1600)}) async {
  await pumpRoutes(
    tester,
    routes: [
      GoRoute(
        path: '/lobby',
        builder: (_, _) => const LobbyScreen(roomId: _roomId),
      ),
    ],
    initialLocation: '/lobby',
    overrides: apiOverrides(AsyncFakeAdapter(backend.handle)),
    size: size,
  );
  await pumpFor(tester, frames: 20);
  return backend;
}

Finder _seatFinder(int slot, int seat) => find.descendant(
  of: find.byWidgetPredicate((w) => w is SlotTeamPanel && w.slot.slotNumber == slot),
  matching: find.byWidgetPredicate((w) => w is SlotSeat && w.seat.seatNumber == seat),
);

Finder _brSeat(int slot, int seat) => find.descendant(
  of: find.byWidgetPredicate((w) => w is BrSlotCard && w.slot.slotNumber == slot),
  matching: find.byWidgetPredicate((w) => w is BrSeat && w.seat.seatNumber == seat),
);

/// Whether any box under [finder] draws a border (frames and rings do).
bool _hasBorder(WidgetTester tester, Finder finder) {
  bool bordered(Decoration? d) => d is BoxDecoration && d.border != null;
  final boxes = find.descendant(
    of: finder,
    matching: find.byWidgetPredicate((w) => w is Container || w is DecoratedBox),
  );
  return tester
      .widgetList(boxes)
      .any(
        (w) => w is Container
            ? bordered(w.decoration) || bordered(w.foregroundDecoration)
            : bordered((w as DecoratedBox).decoration),
      );
}

void main() {
  setUpAll(loadKzFonts);

  test('seats are split into balanced, centered rows of at most three', () {
    List<int> shape(int n) => balancedRows(List.generate(n, (i) => i)).map((r) => r.length).toList();
    expect(shape(1), [1]);
    expect(shape(2), [2]);
    expect(shape(3), [3]);
    expect(shape(4), [2, 2]);
    expect(shape(5), [3, 2]);
    expect(shape(6), [3, 3]);
    expect(shape(7), [3, 3, 1]);
  });

  testWidgets('a 5v5 room renders blue and red versus panels of five seats with the VS divider', (tester) async {
    final backend = _Backend(
      room: _room(format: 'squad', slotSize: 5, slotCount: 2, registered: 4),
      slots: [
        {
          'slot_number': 1,
          'pending_invitations': 0,
          'seats': [
            _seat(1, _player('a1', 'ImRezAYT')),
            _seat(2, _player('a2', 'MissJis')),
            _seat(3, _player('a3', 'SL | SILVER')),
            _seat(4),
            _seat(5),
          ],
        },
        {
          'slot_number': 2,
          'pending_invitations': 1,
          'seats': [_seat(1, _player('b1', 'Player 1')), _seat(2), _seat(3), _seat(4), _seat(5)],
        },
      ],
    );
    await _pumpLobby(tester, backend);

    expect(find.byKey(const ValueKey('slot-teams-versus')), findsOneWidget);
    expect(find.byType(VersusDivider), findsOneWidget);
    expect(find.text('VS'), findsOneWidget);
    final panels = tester.widgetList<SlotTeamPanel>(find.byType(SlotTeamPanel)).toList();
    expect(panels.map((p) => p.palette), [SlotTeamPalette.blue, SlotTeamPalette.red]);
    expect(find.text('ImRezAYT'), findsOneWidget);
    expect(find.text('SL | SILVER'), findsOneWidget);
    expect(find.text('رزرو'), findsOneWidget);
    expect(find.descendant(of: find.byType(SlotTeamsView), matching: find.text('خالی')), findsNWidgets(5));

    for (final slot in [1, 2]) {
      expect(
        find.descendant(
          of: find.byWidgetPredicate((w) => w is SlotTeamPanel && w.slot.slotNumber == slot),
          matching: find.byType(SlotSeat),
        ),
        findsNWidgets(5),
      );
    }
    final first = tester.getRect(_seatFinder(1, 1));
    final second = tester.getRect(_seatFinder(1, 2));
    final third = tester.getRect(_seatFinder(1, 3));
    final fourth = tester.getRect(_seatFinder(1, 4));
    final fifth = tester.getRect(_seatFinder(1, 5));
    expect(first.top, second.top);
    expect(third.top, first.top);
    expect(fourth.top, greaterThan(first.bottom));
    expect(fifth.top, fourth.top);
    expect((fourth.center.dx + fifth.center.dx) / 2, closeTo(second.center.dx, 1));
    expect((fifth.center.dx - fourth.center.dx).abs(), greaterThan((second.center.dx - first.center.dx).abs()));
    final top = first.expandToInclude(third);
    final bottom = fourth.expandToInclude(fifth);
    expect(bottom.left, greaterThan(top.left));
    expect(bottom.right, lessThan(top.right));
    final avatar = tester.getSize(find.descendant(of: _seatFinder(1, 1), matching: find.byType(Image)));
    expect(avatar.width, closeTo(avatar.height, 0.01));
    expect(avatar.width, greaterThan(60));

    // Seats and the lobby header show bare avatars and the in-game name only.
    expect(find.byKey(const ValueKey('slot-seat-avatar')), findsWidgets);
    for (final seat in tester.widgetList<SlotSeat>(find.byType(SlotSeat)).where((s) => s.seat.occupied)) {
      expect(_hasBorder(tester, find.byWidget(seat)), isFalse);
    }
    expect(find.text('Solo'), findsWidgets);
    expect(find.text('Solo Player'), findsNothing);
    expect(find.byType(FramedAvatar), findsNothing);
    expect(find.text('6977736820432306177'), findsOneWidget);
    expect(find.text('KZ202 | SQUAD | MULTIPLAYER'), findsOneWidget);
  });

  testWidgets('many solo slots fall back to a three column grid of alternating team tiles', (tester) async {
    final backend = _Backend(
      room: _room(format: 'solo', slotSize: 1, slotCount: 6, registered: 2),
      slots: [
        for (var i = 1; i <= 6; i++)
          {
            'slot_number': i,
            'pending_invitations': 0,
            'seats': [_seat(1, i <= 2 ? _player('p$i', 'Player $i') : null)],
          },
      ],
    );
    await _pumpLobby(tester, backend);

    expect(find.byKey(const ValueKey('slot-teams-grid')), findsOneWidget);
    expect(find.byType(VersusDivider), findsNothing);
    final panels = tester.widgetList<SlotTeamPanel>(find.byType(SlotTeamPanel)).toList();
    expect(panels, hasLength(6));
    expect(panels.map((p) => p.palette).toSet(), {SlotTeamPalette.blue, SlotTeamPalette.red});
    expect(find.widgetWithText(KzButton, 'نشستن تیمی'), findsNothing);
    final a = tester.getRect(find.byWidget(panels[0]));
    final b = tester.getRect(find.byWidget(panels[1]));
    final d = tester.getRect(find.byWidget(panels[3]));
    expect(a.top, b.top);
    expect(d.top, greaterThan(a.bottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping a free seat registers in exactly that slot and seat', (tester) async {
    final backend = _Backend(
      room: _room(format: 'duo', slotSize: 2, slotCount: 4, game: 'battle_royale'),
      slots: [
        for (var i = 1; i <= 4; i++)
          {
            'slot_number': i,
            'pending_invitations': 0,
            'seats': [_seat(1), _seat(2)],
          },
      ],
    );
    await _pumpLobby(tester, backend);

    await tester.tap(_brSeat(3, 2));
    await pumpFor(tester);
    await tester.tap(find.widgetWithText(KzButton, 'ثبت‌نام').last);
    await pumpFor(tester, frames: 20);

    final register = backend.writes.singleWhere((r) => r.path.endsWith('/register'));
    expect(register.data, {'slot_number': 3, 'seat_number': 2});
  });

  testWidgets('a multiplayer duo room keeps the blue and red teammates look per slot', (tester) async {
    final backend = _Backend(
      room: _room(format: 'duo', slotSize: 2, slotCount: 4),
      slots: [
        for (var i = 1; i <= 4; i++)
          {
            'slot_number': i,
            'pending_invitations': 0,
            'seats': [_seat(1), _seat(2)],
          },
      ],
    );
    await _pumpLobby(tester, backend);

    expect(find.byKey(const ValueKey('slot-teams-grid')), findsOneWidget);
    expect(find.byKey(const ValueKey('br-slot-grid')), findsNothing);
    expect(find.byType(SlotTeamPanel), findsNWidgets(4));
  });

  testWidgets(
    'a battle royale squad room shows bare avatars, my in-game name, tints my card and has no reserve or team status',
    (tester) async {
      final backend = _Backend(
        room: _room(format: 'squad', slotSize: 4, slotCount: 6, registered: 5, game: 'battle_royale'),
        slots: [
          {
            'slot_number': 1,
            'pending_invitations': 0,
            'seats': [
              _seat(1, _player(_meId, 'Solo Player')),
              _seat(2, _player('a2', 'ImRezAYT')),
              _seat(3, _player('a3', 'MissJis')),
              _seat(4, _player('a4', 'SL | SILVER')),
            ],
          },
          {
            'slot_number': 2,
            'pending_invitations': 1,
            'seats': [_seat(1, _player('b1', 'Gold Team')), _seat(2), _seat(3), _seat(4)],
          },
          for (var i = 3; i <= 6; i++)
            {
              'slot_number': i,
              'pending_invitations': 0,
              'seats': [_seat(1), _seat(2), _seat(3), _seat(4)],
            },
        ],
      );
      await _pumpLobby(tester, backend);

      expect(find.byKey(const ValueKey('br-slot-grid')), findsOneWidget);
      expect(find.byType(SlotTeamPanel), findsNothing);
      expect(find.byType(BrSlotCard), findsNWidgets(6));
      for (var i = 1; i <= 6; i++) {
        expect(find.text('تیم | $i'), findsOneWidget);
      }
      final one = tester.getRect(find.byWidgetPredicate((w) => w is BrSlotCard && w.slot.slotNumber == 1));
      final two = tester.getRect(find.byWidgetPredicate((w) => w is BrSlotCard && w.slot.slotNumber == 2));
      final three = tester.getRect(find.byWidgetPredicate((w) => w is BrSlotCard && w.slot.slotNumber == 3));
      expect(one.top, two.top);
      expect(one.width, closeTo(two.width, 0.01));
      expect(three.top, greaterThan(one.bottom));

      Iterable<String> assets(Finder seat) => tester
          .widgetList<Image>(find.descendant(of: seat, matching: find.byType(Image)))
          .map((i) => i.image)
          .map((p) => p is ResizeImage ? p.imageProvider : p)
          .whereType<AssetImage>()
          .map((p) => p.assetName);
      // Every taken seat, mine included, shows a bare avatar: no frame art, no border.
      for (final seat in [_brSeat(1, 1), _brSeat(1, 2), _brSeat(1, 3), _brSeat(1, 4), _brSeat(2, 1)]) {
        expect(assets(seat).where((a) => a.contains('frame')), isEmpty);
        expect(find.descendant(of: seat, matching: find.byKey(const ValueKey('br-seat-avatar'))), findsOneWidget);
        expect(find.descendant(of: seat, matching: find.byKey(const ValueKey('bare-avatar'))), findsOneWidget);
        expect(_hasBorder(tester, seat), isFalse);
      }
      // My seat carries my in-game name, never my display name.
      expect(find.descendant(of: _brSeat(1, 1), matching: find.text('Solo')), findsOneWidget);
      expect(find.text('Solo Player'), findsNothing);
      expect(assets(_brSeat(2, 2)), contains(BrSlotStyle.emptySeat));
      expect(find.text('رزرو'), findsNothing);
      expect(find.text('Gold Team'), findsOneWidget);
      expect(find.text('تیم کامل'), findsNothing);
      expect(find.textContaining('جای خالی'), findsNothing);
      expect(find.text('نشستن تیمی'), findsNothing);
      expect(find.textContaining('رزرو برای دعوت'), findsNothing);

      BoxDecoration cardFill(int slot) => tester
          .widgetList<DecoratedBox>(
            find.descendant(
              of: find.byWidgetPredicate((w) => w is BrSlotCard && w.slot.slotNumber == slot),
              matching: find.byType(DecoratedBox),
            ),
          )
          .map((d) => d.decoration)
          .whereType<BoxDecoration>()
          .firstWhere((d) => d.borderRadius != null);
      expect(cardFill(1).color, BrSlotStyle.mineCard);
      expect(cardFill(1).border, isNull);
      expect(cardFill(2).color, BrSlotStyle.card);
      expect(cardFill(2).border, isNull);
      expect(BrSlotStyle.mineCard, isNot(BrSlotStyle.card));

      await tester.tap(_brSeat(2, 4));
      await pumpFor(tester);
      expect(find.text('ثبت‌نام در این جایگاه'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a battle royale solo room packs single seat cards four per row', (tester) async {
    final backend = _Backend(
      room: _room(format: 'solo', slotSize: 1, slotCount: 8, registered: 1, game: 'battle_royale'),
      slots: [
        for (var i = 1; i <= 8; i++)
          {
            'slot_number': i,
            'pending_invitations': 0,
            'seats': [_seat(1, i == 1 ? _player('p1', 'Player 1') : null)],
          },
      ],
    );
    await _pumpLobby(tester, backend);

    final cards = find.byType(BrSlotCard);
    expect(cards, findsNWidgets(8));
    expect(tester.getRect(cards.at(0)).top, tester.getRect(cards.at(3)).top);
    expect(tester.getRect(cards.at(4)).top, greaterThan(tester.getRect(cards.at(0)).bottom));
    expect(find.text('نشستن تیمی'), findsNothing);
    expect(find.textContaining('جای خالی'), findsNothing);

    await tester.tap(find.byWidgetPredicate((w) => w is BrSeat && !w.seat.occupied).first);
    await pumpFor(tester);
    await tester.tap(find.widgetWithText(KzButton, 'ثبت‌نام').last);
    await pumpFor(tester, frames: 20);
    expect(backend.writes.singleWhere((r) => r.path.endsWith('/register')).data, {'slot_number': 2, 'seat_number': 1});
  });
}
