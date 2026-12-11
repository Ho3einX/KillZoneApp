import 'package:flutter_test/flutter_test.dart';
import 'package:killzone/core/network/paginated.dart';
import 'package:killzone/data/models/home.dart';
import 'package:killzone/data/models/ranking.dart';
import 'package:killzone/data/models/notification.dart';
import 'package:killzone/data/models/room.dart';
import 'package:killzone/data/models/team.dart';
import 'package:killzone/data/models/user.dart';
import 'package:killzone/data/models/wallet.dart';

Map<String, Object?> roomJson({Map<String, Object?>? registration}) => {
  'id': '16ae9b24-1a4b-4fce-9f3f-3c751dcc07f6',
  'display_name': 'Battle Royale | 60',
  'code': 60,
  'kind': 'room',
  'kind_label': 'اتاق',
  'game_type': 'battle_royale',
  'game_type_label': 'بتل رویال',
  'team_format': 'squad',
  'team_format_label': 'اسکواد',
  'player_capacity': 100,
  'slot_size': 4,
  'slot_count': 25,
  'registered_count': 64,
  'free_seats': 36,
  'is_free': false,
  'entry_fee': 30000,
  'entry_fee_label': '30,000 تومان',
  'platform_fee_bps': 1000,
  'platform_fee_per_entry': 3000,
  'refund_policy': {'cancel_refund_bps': 10000, 'leave_allowed': true, 'leave_refund_bps': 5000},
  'payout_model': 'team_placement',
  'payout_model_label': 'رتبه تیمی',
  'payout_config': {'remainder_policy': 'platform', 'sponsor_amount': 0},
  'projection': {
    'is_estimate': true,
    'note': 'تخمینی',
    'distributable_at_current': 1728000,
    'distributable_at_full_capacity': 2700000,
    'per_kill_amount': null,
    'kill_budget': null,
    'rows': [
      {'place': 1, 'estimated_at_current': 864000, 'estimated_at_full_capacity': 1350000},
    ],
  },
  'description': null,
  'rules': 'بدون هک',
  'image_file_id': null,
  'start_mode': 'scheduled',
  'start_at': '2026-12-09T17:00:00Z',
  'registration_deadline': '2026-12-09T15:00:00Z',
  'status': 'open',
  'status_label': 'در حال ثبت‌نام',
  'started_at': null,
  'completed_at': null,
  'cancelled_at': null,
  'created_at': '2026-12-06T10:00:00Z',
  'my_registration': registration,
};

void main() {
  test('Room parses fees, refund policy, projection and registration', () {
    final room = Room.fromJson(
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
    expect(room.isTeamFormat, isTrue);
    expect(room.refundPolicy.leaveRefundBps, 5000);
    expect(room.projection.rows.single.position, 1);
    expect(room.projection.rows.single.atFull, 1350000);
    expect(room.prizePool, 2700000);
    expect(room.isRegistered, isTrue);
    expect(room.myRegistration?.slotNumber, 3);
    expect(room.startAt, DateTime.utc(2026, 12, 9, 17));
    expect(room.fillRatio, closeTo(0.64, 0.001));
  });

  test('Room tolerates a missing registration', () {
    final room = Room.fromJson(roomJson());
    expect(room.myRegistration, isNull);
    expect(room.isRegistered, isFalse);
  });

  test('Paginated parses items and pagination', () {
    final page = Paginated.fromJson({
      'items': [roomJson(), roomJson()],
      'pagination': {'page': 1, 'per_page': 2, 'total': 5, 'total_pages': 3},
    }, Room.fromJson);
    expect(page.items, hasLength(2));
    expect(page.hasMore, isTrue);
  });

  test('RoomSlots exposes occupancy and team names', () {
    final slots = RoomSlots.fromJson({
      'room_id': 'r1',
      'movement_locked': false,
      'slots': [
        {
          'slot_number': 1,
          'seats': [
            {
              'seat_number': 1,
              'occupied': true,
              'player': {'id': 'u1', 'display_name': 'Ali', 'avatar': 'avatar_02'},
              'registered_with_team': {'id': 't1', 'name': 'Shadows'},
            },
            {'seat_number': 2, 'occupied': false, 'player': null, 'registered_with_team': null},
          ],
        },
      ],
    });
    final slot = slots.slots.single;
    expect(slot.occupiedCount, 1);
    expect(slot.teamName, 'Shadows');
    expect(slot.seats.first.player?.name, 'Ali');
    final mine = slots.withPlayerName('u1', 'AliKZ');
    expect(mine.slots.single.seats.first.player?.name, 'AliKZ');
    expect(mine.slots.single.seats.first.player?.avatar, 'avatar_02');
    expect(mine.slots.single.teamName, 'Shadows');
    expect(identical(slots.withPlayerName('u1', '  '), slots), isTrue);
  });

  test('RoomResult merges participants with kill rows and placements', () {
    final result = RoomResult.fromJson({
      'room': {'id': 'r', 'display_name': 'BR | 63', 'status': 'completed', 'payout_model': 'kill_based'},
      'result': {
        'status': 'published',
        'status_label': 'منتشرشده',
        'version': 1,
        'payload': {
          'mode': 'kill',
          'players': [
            {'user_id': 'a', 'kills': 5},
            {'user_id': 'b', 'kills': 12},
          ],
          'winners': [
            {'rank': 1, 'user_id': 'b'},
          ],
          'placements': [],
        },
        'published_at': '2026-12-06T10:00:00Z',
      },
      'participants': [
        {'user_id': 'a', 'display_name': 'Ali', 'slot_number': 1, 'absent': false},
        {'user_id': 'b', 'display_name': 'Sara', 'slot_number': 2, 'absent': false},
      ],
    });
    expect(result.players.first.name, 'Sara');
    expect(result.players.first.kills, 12);
    expect(result.placements.single.label, 'Sara');
  });

  test('Me parses privacy and masked card', () {
    final me = Me.fromJson({
      'id': 'u',
      'email': 'p@gmail.com',
      'codm_uid': '6789012345',
      'codm_username': 'Ghost',
      'phone': '09123456789',
      'display_name': 'گوست',
      'avatar': 'avatar_04',
      'status': 'active',
      'status_label': 'فعال',
      'score': 340,
      'privacy': {
        'show_codm_uid': false,
        'show_rank': true,
        'show_score': true,
        'show_badges': true,
        'show_matches': false,
        'show_join_date': true,
      },
      'bank_card': {'masked': '411111******1111', 'holder': 'علی', 'confirmed_at': '2026-12-06T10:00:00Z'},
      'joined_at': '2026-12-01T10:00:00Z',
    });
    expect(me.privacy.showMatches, isFalse);
    expect(me.bankCard?.last4, '1111');
    expect(me.privacy.copyWith(showMatches: true).toJson()['show_matches'], isTrue);
  });

  test('Team, ledger and notification parse', () {
    final team = Team.fromJson({
      'id': 't',
      'name': 'Alpha',
      'size': 4,
      'status': 'active',
      'members_count': 1,
      'is_full': false,
      'leader': {'id': 'u', 'display_name': 'P', 'avatar': 'avatar_01'},
      'members': [
        {'id': 'u', 'display_name': 'P', 'avatar': 'avatar_01', 'role': 'leader', 'role_label': 'سرگروه'},
      ],
      'invite_code': 'H6EKJQ8W',
      'is_leader': true,
    });
    expect(team.members.single.isLeader, isTrue);

    final entry = LedgerEntry.fromJson({
      'id': 3,
      'type': 'room_entry_fee',
      'type_label': 'هزینه ورود اتاق',
      'bucket': 'available',
      'amount': -10000,
      'direction': 'debit',
      'balance_after': 15000,
      'status': 'completed',
      'description': 'پرداخت',
      'created_at': '2026-12-06T10:00:00Z',
    });
    expect(entry.isCredit, isFalse);
    expect(LedgerType.roomEntryFee.apiValue, 'room_entry_fee');

    final n = AppNotification.fromJson({
      'id': 2,
      'type': 'ticket_reply',
      'title': 'پاسخ پشتیبانی',
      'body': 'پاسخ داده شد',
      'deep_link': {'type': 'ticket', 'id': 'abc'},
      'read': false,
    });
    expect(n.deepLink?.type, 'ticket');
    expect(n.markRead().read, isTrue);
  });

  test('HomeData parses grouped available rooms', () {
    final home = HomeData.fromJson({
      'profile': {
        'id': 'u',
        'display_name': 'P',
        'avatar': 'avatar_01',
        'score': 150,
        'rank': null,
        'position_in_rank': null,
      },
      'wallet': {'available': 0, 'reserved': 0, 'total': 0},
      'notifications': {'unread_count': 3, 'poll_after_seconds': 30},
      'banners': [],
      'announcements': [],
      'top_players': [],
      'latest_deposits': [
        {'display_name': 'Mo****', 'amount': 50000, 'approved_at': '2026-12-06T10:00:00Z'},
      ],
      'my_active_rooms': [],
      'available_rooms': {
        'battle_royale': {
          'solo': [roomJson()],
          'duo': [],
          'squad': [],
        },
        'multiplayer': {
          'solo': [],
          'duo': [],
          'squad': [roomJson()],
        },
      },
    });
    expect(home.unread.count, 3);
    expect(home.availableRooms.rooms(), hasLength(2));
    expect(home.availableRooms.rooms(gameType: 'multiplayer'), hasLength(1));
    expect(home.latestDeposits.single.amount, 50000);
  });

  group('in-game name', () {
    test('playerNameFrom prefers codm_username and falls back to display_name only when it is missing', () {
      expect(playerNameFrom({'codm_username': 'Ghost', 'display_name': 'گوست'}), 'Ghost');
      expect(playerNameFrom({'codm_username': '  ', 'display_name': 'Player 1'}), 'Player 1');
      expect(playerNameFrom({'display_name': 'Player 1'}), 'Player 1');
      expect(playerNameFrom(<String, Object?>{}), '');
    });

    test('player models read the in-game name wherever the payload has it', () {
      final user = UserSummary.fromJson({
        'id': 'u',
        'display_name': 'D',
        'codm_username': 'Ign',
        'avatar': 'avatar_01',
      });
      expect(user.name, 'Ign');
      final entry = LeaderboardEntry.fromJson({'id': 'u', 'display_name': 'D', 'codm_username': 'Ign', 'position': 1});
      expect(entry.name, 'Ign');
      final profile = PublicProfile.fromJson({'id': 'u', 'display_name': 'D', 'codm_username': 'Ign', 'avatar': ''});
      expect(profile.name, 'Ign');
      final member = TeamMember.fromJson({'id': 'u', 'display_name': 'D', 'codm_username': 'Ign', 'role': 'member'});
      expect(member.name, 'Ign');
      final home = HomeProfile.fromJson({'id': 'u', 'display_name': 'D', 'codm_username': 'Ign', 'score': 1});
      expect(home.name, 'Ign');
    });

    test('my own leaderboard row takes my in-game name; other rows are untouched', () {
      final mine = LeaderboardEntry.fromJson({'id': 'me', 'display_name': 'D', 'position': 4, 'score': 10});
      final other = LeaderboardEntry.fromJson({'id': 'x', 'display_name': 'Other', 'position': 5});
      expect(mine.withNameFor('me', 'MyIgn').name, 'MyIgn');
      expect(mine.withNameFor('me', 'MyIgn').score, 10);
      expect(identical(other.withNameFor('me', 'MyIgn'), other), isTrue);
    });

    test('result participants and placements use the in-game name when present', () {
      final result = RoomResult.fromJson({
        'room': {'id': 'r', 'display_name': 'BR | 1', 'status': 'completed', 'payout_model': 'placement'},
        'result': {
          'payload': {
            'players': <Object?>[],
            'placements': [
              {'user_id': 'a', 'place': 1},
            ],
          },
        },
        'participants': [
          {'user_id': 'a', 'display_name': 'Ali', 'codm_username': 'AliKZ', 'slot_number': 1},
        ],
      });
      expect(result.players.single.name, 'AliKZ');
      expect(result.placements.single.label, 'AliKZ');
      expect(result.roomName, 'BR | 1');
    });
  });
}
