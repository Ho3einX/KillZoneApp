import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:killzone/data/models/ranking.dart';
import 'package:killzone/features/leaderboard/leaderboard_screen.dart';
import 'package:killzone/features/leaderboard/season_leaderboard_screen.dart';
import 'package:killzone/ui/theme.dart';
import 'package:killzone/ui/widgets/glass.dart';
import 'package:killzone/ui/widgets/media.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_adapter.dart';
import '../support/leaderboard_fixtures.dart';
import '../support/test_app.dart';

List<LeaderboardEntry> _entries(int count) => tierEntries(count).map(LeaderboardEntry.fromJson).toList();

Future<void> _pumpWidget(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(375, 812) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: KzTheme.material(),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Material(
          type: MaterialType.transparency,
          child: Align(alignment: Alignment.topCenter, child: child),
        ),
      ),
    ),
  );
  await tester.pump();
}

Future<void> _pumpScreen(WidgetTester tester, String location, {int entries = 12}) async {
  await pumpRoutes(
    tester,
    size: const Size(375, 812),
    initialLocation: location,
    routes: [
      GoRoute(
        path: '/leaderboard',
        builder: (_, _) => const KzScaffold(body: LeaderboardScreen()),
      ),
      GoRoute(
        path: '/season/:id',
        builder: (_, s) => SeasonLeaderboardScreen(seasonId: int.parse(s.pathParameters['id']!)),
      ),
    ],
    overrides: apiOverrides(FakeAdapter((o) => leaderboardHandler(o, entries: entries))),
  );
  await pumpFor(tester);
}

Rect _step(WidgetTester tester, int slot) => tester.getRect(find.byKey(ValueKey('podium-step-$slot')));

void main() {
  testWidgets('podium puts 1st in the centre and tallest, 2nd on the RTL start side, 3rd lowest', (tester) async {
    await _pumpWidget(tester, Podium(entries: _entries(3)));
    final first = _step(tester, 1);
    final second = _step(tester, 2);
    final third = _step(tester, 3);

    expect(first.height, greaterThan(second.height));
    expect(second.height, greaterThan(third.height));
    // All steps stand on the same floor.
    expect(first.bottom, second.bottom);
    expect(second.bottom, third.bottom);
    // RTL: 2nd on the right of the winner, 3rd on the left.
    expect(second.center.dx, greaterThan(first.center.dx));
    expect(third.center.dx, lessThan(first.center.dx));
    expect(first.center.dx, closeTo(375 / 2, 1));
    // Each step carries its player's name, score and Persian rank number.
    expect(find.text('آرمان شکاری'), findsOneWidget);
    expect(find.text('۳٬۴۲۰ امتیاز'), findsOneWidget);
    for (final n in ['۱', '۲', '۳']) {
      expect(find.text(n), findsOneWidget);
    }
    expect(find.byType(PlayerAvatar), findsNWidgets(3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('podium with fewer than 3 players keeps the winner centred', (tester) async {
    await _pumpWidget(tester, Podium(entries: _entries(1)));
    expect(find.byKey(const ValueKey('podium-step-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('podium-step-2')), findsNothing);
    expect(find.byKey(const ValueKey('podium-step-3')), findsNothing);
    expect(_step(tester, 1).center.dx, closeTo(375 / 2, 1));

    await _pumpWidget(tester, Podium(entries: _entries(2)));
    expect(find.byKey(const ValueKey('podium-step-3')), findsNothing);
    expect(_step(tester, 2).center.dx, greaterThan(_step(tester, 1).center.dx));
    expect(_step(tester, 1).center.dx, closeTo(375 / 2, 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('leaderboard with two players shows only the podium', (tester) async {
    await _pumpScreen(tester, '/leaderboard', entries: 2);
    expect(find.byKey(const ValueKey('podium-step-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('podium-step-2')), findsOneWidget);
    expect(find.byKey(const ValueKey('podium-step-3')), findsNothing);
    expect(find.byType(LeaderRow), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('avatar falls back to initials when the avatar key is missing', (tester) async {
    expect(PlayerAvatar.initials('سارا کیانی'), 'س\u200cک');
    expect(PlayerAvatar.initials('ghost'), 'G');
    expect(PlayerAvatar.initials('  '), '؟');
    expect(AvatarArt.tryAssetFor(''), isNull);
    expect(AvatarArt.tryAssetFor('avatar_02'), isNotNull);

    await _pumpWidget(
      tester,
      const Column(
        children: [
          PlayerAvatar(key: ValueKey('empty'), avatarKey: '', name: 'نیما رستمی'),
          PlayerAvatar(key: ValueKey('art'), avatarKey: 'avatar_02', name: 'سارا کیانی'),
        ],
      ),
    );
    final empty = find.byKey(const ValueKey('empty'));
    final art = find.byKey(const ValueKey('art'));
    expect(find.descendant(of: empty, matching: find.byKey(const ValueKey('avatar-initials'))), findsOneWidget);
    expect(find.descendant(of: empty, matching: find.text('ن\u200cر')), findsOneWidget);
    expect(find.descendant(of: art, matching: find.byType(Image)), findsOneWidget);
    expect(find.descendant(of: art, matching: find.byKey(const ValueKey('avatar-initials'))), findsNothing);
  });

  testWidgets('rows show Persian rank digits, tier label, and highlight the current player', (tester) async {
    await _pumpScreen(tester, '/leaderboard');
    // Ranks 4+ are rows; the top three are on the podium only.
    expect(find.byType(LeaderRow), findsWidgets);
    expect(find.byKey(const ValueKey('leader-row-a1f3c2d4-1111-4b6e-9a01-000000000001')), findsNothing);
    final row4 = find.byKey(const ValueKey('leader-row-a1f3c2d4-1111-4b6e-9a01-000000000004'));
    expect(find.descendant(of: row4, matching: find.text('۴')), findsOneWidget);
    expect(find.descendant(of: row4, matching: find.text('الماس')), findsOneWidget);
    expect(find.text('4'), findsNothing);

    final me = find.byKey(const ValueKey('leader-row-$kzMyId'));
    expect(find.descendant(of: me, matching: find.text('شما')), findsOneWidget);
    expect(tester.widget<GlassCard>(me).tint, GlassTint.blue);
    expect(find.descendant(of: row4, matching: find.text('شما')), findsNothing);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('leader-row-a1f3c2d4-1111-4b6e-9a01-000000000010')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('۱۰'), findsOneWidget);
    expect(find.text('10'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('archived season rows show avatars, rank_name and position_in_rank', (tester) async {
    await _pumpScreen(tester, '/season/2');
    final row = find.byKey(const ValueKey('leader-row-a1f3c2d4-1111-4b6e-9a01-000000000004'));
    expect(find.descendant(of: row, matching: find.text('طلا')), findsOneWidget);
    expect(find.descendant(of: row, matching: find.text('۱')), findsOneWidget);
    expect(find.descendant(of: row, matching: find.byKey(const ValueKey('avatar-initials'))), findsOneWidget);
    final me = find.byKey(const ValueKey('leader-row-$kzMyId'));
    expect(find.descendant(of: me, matching: find.text('شما')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('rankings name players by in-game name: my row from my profile, others from codm_username', (
    tester,
  ) async {
    await _pumpScreen(tester, '/leaderboard');
    final me = find.byKey(const ValueKey('leader-row-$kzMyId'));
    // The leaderboard payload has no codm_username; my own row uses my profile's.
    expect(find.descendant(of: me, matching: find.text('ParsaN')), findsOneWidget);
    expect(find.text('پارسا نوری'), findsNothing);

    // When an entry carries codm_username, the podium and rows show it.
    final withIgn = [
      for (final e in tierEntries(4)) {...e, 'codm_username': 'IGN_${e['position']}'},
    ].map(LeaderboardEntry.fromJson).toList();
    await _pumpWidget(
      tester,
      Column(
        children: [
          Podium(entries: withIgn.take(3).toList()),
          LeaderRow(entry: withIgn[3]),
        ],
      ),
    );
    for (final n in ['IGN_1', 'IGN_2', 'IGN_3', 'IGN_4']) {
      expect(find.text(n), findsOneWidget);
    }
    expect(find.text('آرمان شکاری'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
