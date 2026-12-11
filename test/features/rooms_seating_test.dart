import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:killzone/features/rooms/lobby_screen.dart';
import 'package:killzone/features/teams/team_inbox_screen.dart';
import 'package:killzone/ui/widgets/buttons.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_adapter.dart';
import '../support/test_app.dart';

const _roomId = '16ae9b24-1a4b-4fce-9f3f-3c751dcc07f6';
const _meId = '9d6f3a1e-2b4c-4d8e-9f00-1a2b3c4d5e6f';
const _mateId = 'e5795fb0-f46a-42b9-9130-2fb6c4b8a0f6';
const _teamId = '3543bf99-602b-4569-bdcd-a2ca81c78c49';

Map<String, Object?> _player(String id, String name) => {'id': id, 'display_name': name, 'avatar': 'avatar_02'};

Map<String, Object?> _seat(int n, [Map<String, Object?>? player]) => {
  'seat_number': n,
  'occupied': player != null,
  'player': player,
  'registered_with_team': null,
};

Map<String, Object?> _room({Map<String, Object?>? registration, String game = 'multiplayer'}) => {
  'id': _roomId,
  'display_name': 'Multiplayer | 60',
  'code': 60,
  'kind': 'room',
  'kind_label': 'اتاق',
  'game_type': game,
  'game_type_label': game,
  'team_format': 'squad',
  'team_format_label': 'اسکواد',
  'player_capacity': 12,
  'slot_size': 4,
  'slot_count': 3,
  'registered_count': 5,
  'free_seats': 7,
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
  'my_registration': registration,
};

Map<String, Object?> _slots({bool mineInSlot1 = false}) => {
  'room_id': _roomId,
  'movement_locked': false,
  'slots': [
    {
      'slot_number': 1,
      'pending_invitations': 0,
      'seats': [
        _seat(1, _player(mineInSlot1 ? _meId : 'a1', mineInSlot1 ? 'Me' : 'Ali')),
        _seat(2, _player('a2', 'Reza')),
        _seat(3),
        _seat(4),
      ],
    },
    {
      'slot_number': 2,
      'pending_invitations': 0,
      'seats': [
        _seat(1, _player('b1', 'Kian')),
        _seat(2, _player('b2', 'Nima')),
        _seat(3, _player('b3', 'Sina')),
        _seat(4),
      ],
    },
    {
      'slot_number': 3,
      'pending_invitations': 1,
      'seats': [_seat(1), _seat(2), _seat(3), _seat(4)],
    },
  ],
};

Map<String, Object?> _me() => {
  'id': _meId,
  'email': 'me@example.com',
  'codm_uid': '6789012345',
  'codm_username': 'Ghost',
  'phone': '09123456789',
  'display_name': 'Me',
  'avatar': 'avatar_03',
  'status': 'active',
  'status_label': 'فعال',
  'score': 0,
  'privacy': <String, Object?>{},
  'bank_card': null,
};

Map<String, Object?> _teams() => {
  'items': [
    {
      'id': _teamId,
      'name': 'Alpha',
      'size': 4,
      'status': 'active',
      'members_count': 2,
      'is_full': false,
      'is_leader': false,
      'leader': _player(_mateId, 'Raven'),
      'members': [
        {'id': _meId, 'display_name': 'Me', 'avatar': 'avatar_03', 'role': 'member', 'role_label': 'عضو'},
        {'id': _mateId, 'display_name': 'Raven', 'avatar': 'avatar_05', 'role': 'leader', 'role_label': 'سرگروه'},
      ],
    },
  ],
};

Map<String, Object?> _invitation(String status, {Map<String, Object?>? inviter, Map<String, Object?>? invitee}) => {
  'id': 'inv-$status',
  'kind': 'direct',
  'status': status,
  'status_label': status,
  'fail_reason': null,
  'fail_reason_label': null,
  'room': {'id': _roomId, 'display_name': 'Battle Royale | 60', 'entry_fee': 0, 'is_free': true, 'status': 'open'},
  'team': null,
  'slot_number': 1,
  'inviter': inviter,
  'invitee': invitee,
  'created_at': 'Sun 2026-12-06 2:22 AM (UTC+03:30)',
  'decided_at': null,
};

class _Backend {
  _Backend({this.registered = false, this.game = 'multiplayer'});

  bool registered;
  final String game;
  final List<RequestOptions> writes = [];

  Future<ResponseBody> handle(RequestOptions o) async {
    final path = o.path;
    if (o.method != 'GET') writes.add(o);
    if (o.method == 'GET' && path.endsWith('/rooms/$_roomId')) {
      return jsonBody(
        200,
        ok(
          _room(
            game: game,
            registration: registered
                ? {
                    'status': 'registered',
                    'status_label': 'ثبت‌نام‌شده',
                    'entry_fee_paid': 0,
                    'slot_number': 1,
                    'seat_number': 1,
                  }
                : null,
          ),
        ),
      );
    }
    if (path.endsWith('/slots')) return jsonBody(200, ok(_slots(mineInSlot1: registered)));
    if (path.endsWith('/me')) return jsonBody(200, ok(_me()));
    if (path.endsWith('/teams')) return jsonBody(200, ok(_teams()));
    if (o.method == 'GET' && path.endsWith('/rooms/$_roomId/invitations')) {
      return jsonBody(
        200,
        ok({
          'items': [
            _invitation('pending', invitee: _player(_mateId, 'Raven')),
            _invitation('accepted', invitee: _player('x2', 'Shadow')),
          ],
        }),
      );
    }
    if (path.endsWith('/register')) {
      registered = true;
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
    if (o.method == 'POST' && path.endsWith('/rooms/$_roomId/invitations')) {
      return jsonBody(
        201,
        ok(_invitation('pending', invitee: _player(_mateId, 'Raven')), message: 'دعوت‌نامه ارسال شد.'),
      );
    }
    return jsonBody(200, ok(<String, Object?>{}));
  }
}

List<RouteBase> _routes() => [
  GoRoute(
    path: '/lobby',
    builder: (_, _) => const LobbyScreen(roomId: _roomId),
  ),
  GoRoute(path: '/team-inbox', builder: (_, _) => const TeamInboxScreen()),
];

Finder _button(String label) => find.widgetWithText(KzButton, label);

void main() {
  setUpAll(loadKzFonts);

  testWidgets('multiplayer seat picker shows free, reserved and sit-as-team only where enough seats are open', (
    tester,
  ) async {
    final backend = _Backend();
    await pumpRoutes(
      tester,
      routes: _routes(),
      initialLocation: '/lobby',
      overrides: apiOverrides(AsyncFakeAdapter(backend.handle)),
      size: const Size(390, 1400),
    );
    await pumpFor(tester, frames: 20);

    expect(find.text('صندلی‌ات را انتخاب کن'), findsOneWidget);
    expect(_button('نشستن تصادفی'), findsOneWidget);
    expect(_button('نشستن تیمی'), findsNWidgets(2));
    expect(find.byKey(const ValueKey('slot-teams-grid')), findsOneWidget);
    expect(find.text('رزرو'), findsOneWidget);
    expect(find.text('۱ جای خالی'), findsOneWidget);
  });

  testWidgets('battle royale has no sit-as-team, reserved seats or full-team status', (tester) async {
    final backend = _Backend(game: 'battle_royale');
    await pumpRoutes(
      tester,
      routes: _routes(),
      initialLocation: '/lobby',
      overrides: apiOverrides(AsyncFakeAdapter(backend.handle)),
      size: const Size(390, 1400),
    );
    await pumpFor(tester, frames: 20);

    expect(find.byKey(const ValueKey('br-slot-grid')), findsOneWidget);
    expect(_button('نشستن تصادفی'), findsOneWidget);
    expect(find.textContaining('نشستن تیمی'), findsNothing);
    expect(find.text('رزرو'), findsNothing);
    expect(find.text('رزرو برای دعوت'), findsNothing);
    expect(find.text('تیم کامل'), findsNothing);
    expect(find.textContaining('جای خالی'), findsNothing);
    expect(find.byType(SitAsTeamSheet), findsNothing);
  });

  testWidgets('a seated battle royale player gets no teammate invite or sent invitations', (tester) async {
    final backend = _Backend(registered: true, game: 'battle_royale');
    await pumpRoutes(
      tester,
      routes: _routes(),
      initialLocation: '/lobby',
      overrides: apiOverrides(AsyncFakeAdapter(backend.handle)),
      size: const Size(390, 1600),
    );
    await pumpFor(tester, frames: 20);

    expect(find.text('وضعیت من'), findsOneWidget);
    expect(_button('دعوت هم‌تیمی کنار خودم'), findsNothing);
    expect(find.text('دعوت‌های من'), findsNothing);
    expect(backend.writes, isEmpty);
  });

  testWidgets('random seating registers without choosing a slot', (tester) async {
    final backend = _Backend();
    await pumpRoutes(
      tester,
      routes: _routes(),
      initialLocation: '/lobby',
      overrides: apiOverrides(AsyncFakeAdapter(backend.handle)),
      size: const Size(390, 1400),
    );
    await pumpFor(tester, frames: 20);

    await tester.tap(_button('نشستن تصادفی'));
    await pumpFor(tester);
    await tester.tap(_button('بنشین'));
    await pumpFor(tester, frames: 20);

    final register = backend.writes.singleWhere((r) => r.path.endsWith('/register'));
    expect(register.data, <String, Object?>{});
    expect(register.headers['Idempotency-Key'], isNotNull);
  });

  testWidgets('sit as team seats me in the slot right away and invites the chosen teammate', (tester) async {
    final backend = _Backend();
    await pumpRoutes(
      tester,
      routes: _routes(),
      initialLocation: '/lobby',
      overrides: apiOverrides(AsyncFakeAdapter(backend.handle)),
      size: const Size(390, 1400),
    );
    await pumpFor(tester, frames: 20);

    await tester.tap(_button('نشستن تیمی').first);
    await pumpFor(tester, frames: 20);
    expect(find.text('نشستن تیمی · تیم ۱'), findsOneWidget);
    expect(find.text('Raven'), findsOneWidget);
    expect(find.descendant(of: find.byType(SitAsTeamSheet), matching: find.text('Ghost')), findsNothing);
    // The lobby header names me by my in-game name, never my display name.
    expect(find.text('Ghost'), findsWidgets);
    expect(find.text('Me'), findsNothing);

    await tester.tap(find.text('Raven'));
    await pumpFor(tester, frames: 20);
    await tester.tap(_button('بنشین و دعوت کن'));
    await pumpFor(tester, frames: 30);

    expect(backend.writes.map((r) => r.path.split('/').last).toList(), ['register', 'invitations']);
    expect(backend.writes[0].data, {'slot_number': 1});
    expect(backend.writes[1].data, {'team_id': _teamId, 'user_id': _mateId, 'slot_number': 1});
  });

  testWidgets('a seated player sees the pending and accepted status of sent invitations', (tester) async {
    final backend = _Backend(registered: true);
    await pumpRoutes(
      tester,
      routes: _routes(),
      initialLocation: '/lobby',
      overrides: apiOverrides(AsyncFakeAdapter(backend.handle)),
      size: const Size(390, 1600),
    );
    await pumpFor(tester, frames: 20);

    expect(find.text('دعوت‌های من'), findsOneWidget);
    expect(find.text('در انتظار تأیید'), findsOneWidget);
    expect(find.text('کنار شما نشست'), findsOneWidget);
    expect(_button('دعوت هم‌تیمی کنار خودم'), findsOneWidget);
    expect(_button('نشستن تصادفی'), findsNothing);
  });

  testWidgets('the invitee inbox shows who invited them and accepts with an idempotency key', (tester) async {
    final writes = <RequestOptions>[];
    final adapter = AsyncFakeAdapter((o) async {
      if (o.method == 'POST') {
        writes.add(o);
        return jsonBody(
          200,
          ok(_invitation('accepted', inviter: _player(_meId, 'Ghost')), message: 'دعوت پذیرفته شد.'),
        );
      }
      return jsonBody(
        200,
        ok({
          'items': [_invitation('pending', inviter: _player(_meId, 'Ghost'))],
        }),
      );
    });
    await pumpRoutes(tester, routes: _routes(), initialLocation: '/team-inbox', overrides: apiOverrides(adapter));
    await pumpFor(tester, frames: 20);

    expect(find.text('Ghost'), findsOneWidget);
    expect(find.text('دعوت برای نشستن کنار هم'), findsOneWidget);
    await tester.tap(_button('پذیرش'));
    await pumpFor(tester);
    expect(find.textContaining('کنار Ghost در تیم ۱'), findsOneWidget);
    await tester.tap(_button('پذیرش').last);
    await pumpFor(tester, frames: 20);

    expect(writes.single.path, endsWith('/room-invitations/inv-pending/accept'));
    expect(writes.single.headers['Idempotency-Key'], isNotNull);
  });
}
