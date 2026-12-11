import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:killzone/features/home/home_screen.dart';
import 'package:killzone/features/home/quick_actions.dart';
import 'package:killzone/ui/widgets/glass.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_adapter.dart';
import '../support/home_fixtures.dart';
import '../support/test_app.dart';

Map<String, Object?> _invitation(String id) => {
  'id': id,
  'kind': 'direct',
  'status': 'pending',
  'status_label': 'در انتظار',
  'fail_reason': null,
  'fail_reason_label': null,
  'room': {'id': 'room-1', 'display_name': 'Battle Royale | 60', 'entry_fee': 0, 'is_free': true, 'status': 'open'},
  'team': null,
  'slot_number': 1,
  'inviter': null,
  'invitee': null,
  'created_at': 'Sun 2026-12-06 2:22 AM (UTC+03:30)',
  'decided_at': null,
};

Future<void> _pumpHome(WidgetTester tester, {int invitations = 0, double width = 375}) async {
  await pumpRoutes(
    tester,
    size: Size(width, 812),
    initialLocation: '/home',
    routes: [
      GoRoute(
        path: '/home',
        builder: (_, _) => const KzScaffold(body: HomeScreen()),
      ),
      for (final r in ['/teams', '/support', '/team-inbox'])
        GoRoute(
          path: r,
          builder: (_, _) => Scaffold(body: Text('page $r')),
        ),
    ],
    overrides: apiOverrides(
      FakeAdapter((o) {
        if (o.path.endsWith('/room-invitations')) {
          return jsonBody(
            200,
            ok({
              'items': [for (var i = 0; i < invitations; i++) _invitation('inv-$i')],
              'pagination': {'page': 1, 'per_page': 20, 'total': invitations, 'total_pages': 1},
            }),
          );
        }
        return homeHandler(o);
      }),
    ),
  );
  await pumpFor(tester);
}

Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUpAll(loadKzFonts);

  testWidgets('three equal shortcuts sit in one row right under the profile panel', (tester) async {
    await _pumpHome(tester);
    expect(tester.takeException(), isNull);
    final panel = tester.getRect(find.byKey(homePanelKey));
    final rects = [for (final a in homeQuickActions) tester.getRect(find.byKey(homeQuickActionKey(a.id)))];
    expect(rects, hasLength(3));
    for (final r in rects) {
      expect(r.top, closeTo(panel.bottom + 16, 0.5));
      expect(r.width, closeTo(rects.first.width, 0.5));
      expect(r.height, closeTo(rects.first.height, 0.5));
    }
    // RTL: «تیم من» first on the right, «دعوت‌های تیمی» last on the left.
    expect(rects[0].right, closeTo(375 - 16, 0.5));
    expect(rects[2].left, closeTo(16, 0.5));
    expect(rects[0].left, greaterThan(rects[1].right));
    expect(find.text('تیم من'), findsOneWidget);
    expect(find.text('پشتیبانی'), findsOneWidget);
    expect(find.text('دعوت‌های تیمی'), findsOneWidget);
    expect(find.byType(CountBadge), findsNothing);
    await _unmount(tester);
  });

  testWidgets('the invitations shortcut shows the pending count', (tester) async {
    await _pumpHome(tester, invitations: 3);
    final badge = find.descendant(of: find.byKey(homeQuickActionKey('invitations')), matching: find.byType(CountBadge));
    expect(badge, findsOneWidget);
    expect(find.descendant(of: badge, matching: find.text('۳')), findsOneWidget);
    await _unmount(tester);
  });

  for (final (id, route) in [('team', '/teams'), ('support', '/support'), ('invitations', '/team-inbox')]) {
    testWidgets('«$id» opens $route', (tester) async {
      await _pumpHome(tester);
      await tester.tap(find.byKey(homeQuickActionKey(id)));
      await pumpFor(tester);
      expect(find.text('page $route'), findsOneWidget);
      await _unmount(tester);
    });
  }

  testWidgets('fits a 320 px phone without overflow', (tester) async {
    await _pumpHome(tester, width: 320, invitations: 12);
    expect(tester.takeException(), isNull);
    for (final a in homeQuickActions) {
      final text = tester.widget<Text>(
        find.descendant(of: find.byKey(homeQuickActionKey(a.id)), matching: find.text(a.label)),
      );
      final painter = TextPainter(
        text: TextSpan(text: text.data, style: text.style),
        textDirection: TextDirection.rtl,
      )..layout();
      final box = tester.getRect(find.byKey(homeQuickActionKey(a.id)));
      expect(painter.width, lessThan(box.width - 12), reason: '${a.label} is cut');
      painter.dispose();
    }
    await _unmount(tester);
  });
}
