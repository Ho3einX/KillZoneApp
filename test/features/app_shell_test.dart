import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:killzone/app/app.dart';
import 'package:killzone/app/app_shell.dart';
import 'package:killzone/app/router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_adapter.dart';
import '../support/test_app.dart';

const _branches = ['/home', '/rooms', '/leaderboard', '/wallet', '/notifications', '/profile'];

GoRouter _shellRouter() => GoRouter(
  initialLocation: '/home',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => AppShell(shell: shell),
      branches: [
        for (final path in _branches)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: path,
                builder: (_, _) => Center(child: Text('branch $path')),
              ),
            ],
          ),
      ],
    ),
  ],
);

Future<void> _pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final router = _shellRouter();
  addTearDown(router.dispose);
  final adapter = AsyncFakeAdapter((_) async => jsonBody(200, ok(null)));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [...apiOverrides(adapter), routerProvider.overrideWithValue(router)],
      retry: (_, _) => null,
      child: const KillZoneApp(),
    ),
  );
  await pumpFor(tester);
}

void main() {
  setUpAll(loadKzFonts);

  testWidgets('the app shell lays out right to left', (tester) async {
    await _pumpApp(tester);

    expect(Directionality.of(tester.element(find.text('branch /home'))), TextDirection.rtl);
    expect(Directionality.of(tester.element(find.byType(FloatingNavBar))), TextDirection.rtl);

    final home = tester.getCenter(find.bySemanticsLabel('خانه'));
    final rooms = tester.getCenter(find.bySemanticsLabel('روم‌ها'));
    final profile = tester.getCenter(find.bySemanticsLabel('پروفایل'));
    expect(home.dx, greaterThan(rooms.dx));
    expect(rooms.dx, greaterThan(profile.dx));
    expect(home.dx, greaterThan(390 / 2));
  });

  testWidgets('tapping a tab switches the branch', (tester) async {
    await _pumpApp(tester);

    await tester.tap(find.bySemanticsLabel('کیف پول'));
    await pumpFor(tester);

    expect(find.text('branch /wallet'), findsOneWidget);
    expect(Directionality.of(tester.element(find.text('branch /wallet'))), TextDirection.rtl);
  });

  testWidgets('the floating nav bar steps aside while the keyboard is open', (tester) async {
    await _pumpApp(tester);
    expect(find.bySemanticsLabel('خانه'), findsOneWidget);

    tester.view.viewInsets = const FakeViewPadding(bottom: 300 * 3);
    addTearDown(tester.view.resetViewInsets);
    await pumpFor(tester);

    expect(find.bySemanticsLabel('خانه'), findsNothing);
  });
}
