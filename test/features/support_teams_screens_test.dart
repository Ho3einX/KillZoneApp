import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:killzone/core/network/api_exception.dart';
import 'package:killzone/core/storage/session_store.dart';
import 'package:killzone/features/settings/settings_screen.dart';
import 'package:killzone/features/support/new_ticket_screen.dart';
import 'package:killzone/features/support/support_screen.dart';
import 'package:killzone/features/support/ticket_screen.dart';
import 'package:killzone/features/teams/team_inbox_screen.dart';
import 'package:killzone/features/teams/team_screen.dart';
import 'package:killzone/features/teams/teams_screen.dart';
import 'package:killzone/ui/widgets/fields.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_adapter.dart';
import '../support/test_app.dart';

const _ticketId = 'a42c501d-4921-4f4a-80d2-3ca0a4460466';
const _teamId = '3543bf99-602b-4569-bdcd-a2ca81c78c49';
const _leaderId = '76e85f3c-b717-4467-8831-d5992e969f2a';

Map<String, Object?> _ticket({String status = 'pending', String label = 'در انتظار پذیرش پشتیبانی', int n = 1}) => {
  'id': _ticketId,
  'title': 'مشکل در ورود به اتاق $n',
  'category': {'id': 1, 'code': 'financial', 'name': 'مالی'},
  'status': status,
  'status_label': label,
  'created_at': '2026-12-05T22:52:34Z',
  'updated_at': '2026-12-05T22:52:34Z',
  'closed_at': null,
};

Map<String, Object?> _ticketDetail({List<Map<String, Object?>>? messages, bool withId = true}) => {
  ..._ticket(status: 'open', label: 'باز'),
  if (!withId) 'id': null,
  'messages':
      messages ??
      [
        {
          'id': 1,
          'author': 'user',
          'body': 'سلام، امکان ورود ندارم.',
          'attachments': [],
          'created_at': '2026-12-05T22:52:34Z',
        },
        {'id': 2, 'author': 'support', 'body': 'در حال بررسی', 'attachments': [], 'created_at': '2026-12-05T22:55:00Z'},
      ],
};

Map<String, Object?> _page(List<Map<String, Object?>> items, {int page = 1, int totalPages = 1}) => {
  'items': items,
  'pagination': {'page': page, 'per_page': 20, 'total': items.length, 'total_pages': totalPages},
};

Map<String, Object?> _member(String id, String name, String role) => {
  'id': id,
  'display_name': name,
  'avatar': 'avatar_01',
  'role': role,
  'role_label': role == 'leader' ? 'سرگروه' : 'عضو',
  'joined_at': '2026-12-05T22:52:34Z',
};

Map<String, Object?> _team({bool isLeader = true}) => {
  'id': _teamId,
  'name': 'Alpha',
  'size': 4,
  'status': 'active',
  'members_count': 2,
  'is_full': false,
  'leader': {'id': _leaderId, 'display_name': 'Player 201e72', 'avatar': 'avatar_01'},
  'members': [
    _member(_leaderId, 'Player 201e72', 'leader'),
    _member('e5795fb0-f46a-42b9-9130-2fb6c4b8a0f6', 'Player 213728', 'member'),
  ],
  'created_at': '2026-12-05T22:52:34Z',
  'invite_code': 'H6EKJQ8W',
  'is_leader': isLeader,
};

Map<String, Object?> _invitation() => {
  'id': '2b7b9946-1f19-4d13-9ee2-6139309d3dd6',
  'kind': 'team_member',
  'status': 'pending',
  'status_label': 'در انتظار تصمیم',
  'fail_reason': null,
  'fail_reason_label': null,
  'room': {
    'id': '3bac61e6-913d-45ee-9c9b-d80ba35f5f3c',
    'display_name': 'Battle Royale | 89',
    'entry_fee': 0,
    'is_free': true,
    'status': 'open',
  },
  'team': {'id': _teamId, 'name': 'Alpha'},
  'slot_number': null,
  'created_at': '2026-12-05T22:52:34Z',
  'decided_at': null,
};

MemorySessionStore _signedIn() => MemorySessionStore(
  AuthTokens(
    accessToken: 'access',
    refreshToken: 'refresh',
    sessionId: 's1',
    accessExpiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
  ),
);

final _routes = <RouteBase>[
  GoRoute(
    path: '/',
    builder: (_, _) => const Center(child: Text('root')),
  ),
  GoRoute(path: '/support', builder: (_, _) => const SupportScreen()),
  GoRoute(path: '/support/new', builder: (_, _) => const NewTicketScreen()),
  GoRoute(
    path: '/ticket/:id',
    builder: (_, s) => TicketScreen(ticketId: s.pathParameters['id']!),
  ),
  GoRoute(path: '/teams', builder: (_, _) => const TeamsScreen()),
  GoRoute(
    path: '/team/:id',
    builder: (_, s) => TeamScreen(teamId: s.pathParameters['id']!),
  ),
  GoRoute(path: '/team-inbox', builder: (_, _) => const TeamInboxScreen()),
  GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
];

Future<AsyncFakeAdapter> _open(
  WidgetTester tester,
  String location,
  Future<ResponseBody> Function(RequestOptions o) handler, {
  void Function(ApiException reason)? onSessionExpired,
  MemorySessionStore? store,
}) async {
  final adapter = AsyncFakeAdapter(handler);
  await pumpRoutes(
    tester,
    routes: _routes,
    initialLocation: location,
    overrides: apiOverrides(adapter, store: store ?? _signedIn(), onSessionExpired: onSessionExpired),
  );
  await pumpFor(tester);
  return adapter;
}

Finder _field(String label) =>
    find.descendant(of: find.widgetWithText(KzTextField, label), matching: find.byType(EditableText));

Future<void> _type(WidgetTester tester, String label, String text) async {
  await tester.ensureVisible(_field(label));
  await tester.tap(_field(label));
  await tester.pump();
  await tester.enterText(_field(label), text);
  await tester.pump();
}

Future<void> _finish(WidgetTester tester) async {
  await pumpFor(tester, frames: 100);
  expect(tester.takeException(), isNull);
}

void main() {
  setUpAll(loadKzFonts);

  group('Support', () {
    testWidgets('shows a spinner, then the ticket list', (tester) async {
      final release = Completer<void>();
      final adapter = AsyncFakeAdapter((_) async {
        await release.future;
        return jsonBody(200, ok(_page([_ticket()])));
      });
      await pumpRoutes(
        tester,
        routes: _routes,
        initialLocation: '/support',
        overrides: apiOverrides(adapter, store: _signedIn()),
      );
      await tester.pump();
      expect(find.bySemanticsLabel('در حال بارگذاری'), findsWidgets);

      release.complete();
      await pumpFor(tester);
      expect(find.text('مشکل در ورود به اتاق 1'), findsOneWidget);
      expect(
        find.descendant(of: find.byType(TicketTile), matching: find.text('در انتظار پذیرش پشتیبانی')),
        findsOneWidget,
      );
      await _finish(tester);
    });

    testWidgets('shows the empty state', (tester) async {
      await _open(tester, '/support', (_) async => jsonBody(200, ok(_page([]))));
      expect(find.text('هنوز تیکتی ثبت نکرده‌اید'), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('shows the error state and recovers on retry', (tester) async {
      var calls = 0;
      await _open(tester, '/support', (_) async {
        calls++;
        return calls == 1
            ? jsonBody(500, failure('internal_error', 'خطای داخلی سرور رخ داد.'))
            : jsonBody(200, ok(_page([_ticket()])));
      });
      expect(find.text('بارگذاری انجام نشد'), findsOneWidget);
      expect(find.text('خطای داخلی سرور رخ داد.'), findsOneWidget);

      await tester.tap(find.text('تلاش دوباره'));
      await pumpFor(tester);
      expect(find.text('مشکل در ورود به اتاق 1'), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('a revoked session is reported to the session controller', (tester) async {
      ApiException? expired;
      final store = _signedIn();
      await _open(
        tester,
        '/support',
        (_) async => jsonBody(401, failure('session_revoked', 'نشست شما پایان یافته است.')),
        store: store,
        onSessionExpired: (reason) => expired = reason,
      );
      expect(expired?.code, 'session_revoked');
      expect(store.tokens, isNull);
      expect(find.text('نشست شما پایان یافته است.'), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('loads the next page near the end of the list', (tester) async {
      final adapter = await _open(tester, '/support', (o) async {
        final page = o.queryParameters['page'];
        if (page == 2) return jsonBody(200, ok(_page([_ticket(n: 99)], page: 2, totalPages: 2)));
        return jsonBody(200, ok(_page([for (var i = 1; i <= 20; i++) _ticket(n: i)], totalPages: 2)));
      });
      await tester.scrollUntilVisible(
        find.text('مشکل در ورود به اتاق 99'),
        300,
        scrollable: find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)).first,
      );
      expect(adapter.requests.where((r) => r.queryParameters['page'] == 2), hasLength(1));
      await _finish(tester);
    });

    testWidgets('filters by status', (tester) async {
      final adapter = await _open(tester, '/support', (_) async => jsonBody(200, ok(_page([]))));
      await tester.tap(find.text('باز'));
      await pumpFor(tester);
      expect(adapter.requests.last.queryParameters['status'], 'open');
      expect(find.text('تیکتی با این وضعیت ندارید'), findsOneWidget);
      await _finish(tester);
    });
  });

  group('New ticket', () {
    testWidgets('validates locally, maps server errors and submits once with an idempotency key', (tester) async {
      final release = Completer<void>();
      var creates = 0;
      final adapter = await _open(tester, '/', (o) async {
        if (o.path.endsWith('/ticket-categories')) {
          return jsonBody(
            200,
            ok({
              'items': [
                {'id': 1, 'code': 'financial', 'name': 'مالی'},
              ],
            }),
          );
        }
        creates++;
        if (creates == 1) {
          return jsonBody(
            422,
            failure(
              'validation_failed',
              'اطلاعات ارسال‌شده معتبر نیست.',
              errors: {
                'title': ['موضوع تکراری است.'],
              },
            ),
          );
        }
        await release.future;
        return jsonBody(201, ok({..._ticket(), 'messages': []}, message: 'تیکت ثبت شد.'));
      });
      final router = GoRouter.of(tester.element(find.text('root')));
      String? created;
      unawaited(router.push<String>('/support/new').then((id) => created = id));
      await pumpFor(tester, frames: 40);

      await tester.tap(find.text('ارسال تیکت'));
      await pumpFor(tester);
      expect(find.text('دسته‌بندی را انتخاب کنید.'), findsOneWidget);
      expect(find.text('موضوع باید دست‌کم ۳ نویسه باشد.'), findsOneWidget);
      expect(find.text('متن پیام را بنویسید.'), findsOneWidget);
      expect(adapter.count('/tickets'), 0);

      await tester.tap(find.text('مالی'));
      await _type(tester, 'موضوع', 'مشکل در ورود');
      await _type(tester, 'پیام', 'سلام، امکان ورود ندارم.');
      await tester.ensureVisible(find.text('ارسال تیکت'));
      await tester.tap(find.text('ارسال تیکت'));
      await pumpFor(tester);
      expect(find.text('موضوع تکراری است.'), findsOneWidget);

      await tester.ensureVisible(find.text('ارسال تیکت'));
      await tester.tap(find.text('ارسال تیکت'));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('ارسال تیکت'), warnIfMissed: false);
      await pumpFor(tester);
      expect(adapter.count('/tickets'), 2);
      final post = adapter.requests.last;
      expect(post.headers['Idempotency-Key'], isA<String>());
      expect(post.data, {'category_id': 1, 'title': 'مشکل در ورود', 'body': 'سلام، امکان ورود ندارم.'});

      release.complete();
      await pumpFor(tester);
      expect(created, _ticketId);
      expect(find.text('root'), findsOneWidget);
      await _finish(tester);
    });
  });

  group('Ticket conversation', () {
    testWidgets('renders the thread, rejects an empty reply and appends a sent reply', (tester) async {
      final adapter = await _open(tester, '/ticket/$_ticketId', (o) async {
        if (o.method == 'POST') {
          return jsonBody(
            200,
            ok(
              _ticketDetail(
                withId: false,
                messages: [
                  ...(_ticketDetail()['messages']! as List<Map<String, Object?>>),
                  {'id': 3, 'author': 'user', 'body': 'ممنون', 'attachments': [], 'created_at': '2026-12-05T23:00:00Z'},
                ],
              ),
              message: 'پیام ارسال شد.',
            ),
          );
        }
        return jsonBody(200, ok(_ticketDetail()));
      });
      expect(find.text('سلام، امکان ورود ندارم.'), findsOneWidget);
      expect(find.text('در حال بررسی'), findsOneWidget);
      expect(find.text('بستن تیکت'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('ارسال پیام'));
      await pumpFor(tester);
      expect(find.text('متن پیام را بنویسید.'), findsOneWidget);

      await tester.enterText(
        find.descendant(of: find.byType(KzTextField), matching: find.byType(EditableText)),
        'ممنون',
      );
      await tester.tap(find.bySemanticsLabel('ارسال پیام'));
      await pumpFor(tester);
      expect(adapter.requests.last.path, endsWith('/tickets/$_ticketId/messages'));
      expect(find.text('ممنون'), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('a closed ticket has no composer', (tester) async {
      await _open(
        tester,
        '/ticket/$_ticketId',
        (_) async => jsonBody(200, ok({..._ticketDetail(), 'status': 'closed', 'status_label': 'بسته‌شده'})),
      );
      expect(find.text('این تیکت بسته شده و امکان ارسال پیام ندارد.'), findsOneWidget);
      expect(find.bySemanticsLabel('ارسال پیام'), findsNothing);
      await _finish(tester);
    });
  });

  group('Teams', () {
    testWidgets('lists my teams', (tester) async {
      await _open(tester, '/teams', (o) async {
        if (o.path.endsWith('/room-invitations')) return jsonBody(200, ok({'items': []}));
        return jsonBody(
          200,
          ok({
            'items': [_team()],
          }),
        );
      });
      expect(find.text('Alpha'), findsOneWidget);
      expect(find.text('۲ از ۴'), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('shows the empty state and validates the create sheet', (tester) async {
      final adapter = await _open(tester, '/teams', (_) async => jsonBody(200, ok({'items': []})));
      expect(find.text('هنوز عضو تیمی نیستید'), findsOneWidget);

      await tester.tap(find.text('ساخت تیم').first);
      await pumpFor(tester, frames: 20);
      await tester.enterText(find.byType(EditableText), 'A');
      await tester.tap(find.text('ساخت تیم').last);
      await pumpFor(tester);
      expect(find.text('نام تیم باید بین ۲ تا ۳۲ نویسه باشد.'), findsOneWidget);
      expect(adapter.requests.where((r) => r.method == 'POST'), isEmpty);
      await _finish(tester);
    });

    testWidgets('the leader sees join requests and approves one', (tester) async {
      final adapter = await _open(tester, '/team/$_teamId', (o) async {
        if (o.path.endsWith('/join-requests')) {
          return jsonBody(
            200,
            ok({
              'items': [
                {
                  'id': 7,
                  'user': {'id': 'u-7', 'display_name': 'Player 2332a0', 'avatar': 'avatar_02'},
                  'status': 'pending',
                  'created_at': '2026-12-05T22:52:34Z',
                },
              ],
            }),
          );
        }
        if (o.path.endsWith('/leave-requests')) return jsonBody(200, ok({'items': []}));
        if (o.method == 'POST') return jsonBody(200, ok(_team(), message: 'درخواست عضویت تأیید شد.'));
        return jsonBody(200, ok(_team()));
      });
      expect(find.text('Alpha'), findsOneWidget);
      expect(find.text('H6EKJQ8W'), findsOneWidget);
      expect(find.text('Player 2332a0'), findsOneWidget);
      expect(find.text('درخواست خروجی ثبت نشده است.'), findsOneWidget);
      expect(find.text('حذف تیم'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('پذیرش'),
        200,
        scrollable: find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)).first,
      );
      await tester.tap(find.text('پذیرش'));
      await pumpFor(tester);
      expect(adapter.requests.any((r) => r.path.endsWith('/teams/$_teamId/join-requests/7/approve')), isTrue);
      await _finish(tester);
    });

    testWidgets('a member sees the leave action and no leader tools', (tester) async {
      final adapter = await _open(tester, '/team/$_teamId', (_) async => jsonBody(200, ok(_team(isLeader: false))));
      expect(find.text('خروج از تیم'), findsOneWidget);
      expect(find.text('درخواست‌های عضویت'), findsNothing);
      expect(adapter.requests.where((r) => r.path.contains('requests')), isEmpty);
      await _finish(tester);
    });
  });

  group('Team inbox', () {
    testWidgets('accepts a pending invitation with an idempotency key', (tester) async {
      final adapter = await _open(tester, '/team-inbox', (o) async {
        if (o.method == 'POST') return jsonBody(200, ok(null, message: 'دعوت پذیرفته شد و ثبت‌نام شما انجام شد.'));
        return jsonBody(
          200,
          ok({
            'items': [_invitation()],
          }),
        );
      });
      expect(find.text('Alpha'), findsOneWidget);
      expect(find.text('Battle Royale | 89'), findsOneWidget);

      await tester.tap(find.text('پذیرش'));
      await pumpFor(tester, frames: 20);
      await tester.tap(find.text('پذیرش').last);
      await pumpFor(tester);
      final accept = adapter.requests.firstWhere((r) => r.method == 'POST');
      expect(accept.path, endsWith('/accept'));
      expect(accept.headers['Idempotency-Key'], isA<String>());
      await _finish(tester);
    });

    testWidgets('shows the empty state', (tester) async {
      await _open(tester, '/team-inbox', (_) async => jsonBody(200, ok({'items': []})));
      expect(find.text('دعوت در انتظاری ندارید'), findsOneWidget);
      await _finish(tester);
    });
  });

  group('Settings', () {
    testWidgets('lists sessions and the restriction state', (tester) async {
      await _open(tester, '/settings', (o) async {
        if (o.path.endsWith('/me/restrictions')) return jsonBody(200, ok({'items': []}));
        return jsonBody(
          200,
          ok({
            'items': [
              {
                'id': 's1',
                'current': true,
                'device_name': 'Pixel 8',
                'os': 'Android',
                'last_active_at': '2026-12-06T10:00:00Z',
              },
              {
                'id': 's2',
                'current': false,
                'device_name': 'Galaxy S23',
                'os': 'Android',
                'last_active_at': '2026-12-05T10:00:00Z',
              },
            ],
            'can_revoke_others': false,
            'can_revoke_others_at': '2026-12-11T22:52:19Z',
          }),
        );
      });
      expect(find.text('Android · Pixel 8'), findsOneWidget);
      expect(find.text('همین دستگاه'), findsOneWidget);
      expect(find.text('Android · Galaxy S23'), findsOneWidget);
      expect(find.text('محدودیت فعالی برای حساب شما ثبت نشده است.'), findsOneWidget);
      await _finish(tester);
    });
  });
}
