import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:killzone/app/deep_link_controller.dart';
import 'package:killzone/app/router.dart';
import 'package:killzone/app/session.dart';
import 'package:killzone/core/deeplink/deep_link_platform.dart';
import 'package:material_ui/material_ui.dart';

class _FakePlatform implements DeepLinkPlatform {
  _FakePlatform([this.initial]);

  final Uri? initial;
  final _links = StreamController<Uri>.broadcast();

  void send(String link) => _links.add(Uri.parse(link));

  @override
  Future<Uri?> initialLink() async => initial;

  @override
  Stream<Uri> get links => _links.stream;
}

class _FakeSession extends SessionController {
  _FakeSession(this.initial);

  final SessionStatus initial;

  @override
  SessionState build() => SessionState(status: initial);

  void set(SessionStatus status) => state = SessionState(status: status);
}

class _Harness {
  _Harness(this.container, this.router, this.platform, this.status);

  final ProviderContainer container;
  final GoRouter router;
  final _FakePlatform platform;
  final ValueNotifier<SessionStatus> status;

  String get path => router.state.uri.path;

  void setStatus(SessionStatus next) {
    (container.read(sessionProvider.notifier) as _FakeSession).set(next);
    status.value = next;
  }
}

Future<_Harness> _pump(WidgetTester tester, {required SessionStatus status, String? initialLink}) async {
  final platform = _FakePlatform(initialLink == null ? null : Uri.parse(initialLink));
  final statusNotifier = ValueNotifier(status);
  addTearDown(statusNotifier.dispose);

  GoRoute page(String path) => GoRoute(path: path, builder: (_, s) => Text('page:${s.uri.path}'));
  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: statusNotifier,
    redirect: (_, s) => sessionRedirect(statusNotifier.value, s.matchedLocation),
    routes: [
      for (final p in ['/splash', '/login', '/home', '/wallet', '/settings', '/room/:id', '/room/:id/lobby']) page(p),
    ],
  );
  addTearDown(router.dispose);

  final container = ProviderContainer(
    overrides: [
      deepLinkPlatformProvider.overrideWithValue(platform),
      routerProvider.overrideWithValue(router),
      sessionProvider.overrideWith(() => _FakeSession(status)),
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  container.read(deepLinkControllerProvider);
  await tester.pumpAndSettle();
  return _Harness(container, router, platform, statusNotifier);
}

void main() {
  testWidgets('a launch link opens the room on top of home', (tester) async {
    final h = await _pump(tester, status: SessionStatus.authenticated, initialLink: 'killzone://room/42');

    expect(find.text('page:/room/42'), findsOneWidget);
    expect(h.router.canPop(), isTrue);
    h.router.pop();
    await tester.pumpAndSettle();
    expect(find.text('page:/home'), findsOneWidget);
    expect(h.container.read(deepLinkControllerProvider), isNull);
  });

  testWidgets('a link waits through boot and sign-in, then opens', (tester) async {
    final h = await _pump(tester, status: SessionStatus.booting, initialLink: 'https://killzone.ir/app/room/7/lobby');
    expect(find.text('page:/splash'), findsOneWidget);
    expect(h.container.read(deepLinkControllerProvider), '/room/7/lobby');

    h.setStatus(SessionStatus.unauthenticated);
    await tester.pumpAndSettle();
    expect(find.text('page:/login'), findsOneWidget);
    expect(h.container.read(deepLinkControllerProvider), '/room/7/lobby');

    h.setStatus(SessionStatus.authenticated);
    await tester.pumpAndSettle();
    expect(find.text('page:/room/7/lobby'), findsOneWidget);
    expect(h.path, '/room/7/lobby');
    expect(h.container.read(deepLinkControllerProvider), isNull);
  });

  testWidgets('links while running: settings pushes, a tab switches', (tester) async {
    final h = await _pump(tester, status: SessionStatus.authenticated);
    expect(find.text('page:/home'), findsOneWidget);

    h.platform.send('killzone://settings');
    await tester.pumpAndSettle();
    expect(find.text('page:/settings'), findsOneWidget);
    expect(h.router.canPop(), isTrue);

    h.platform.send('https://killzone.ir/app/wallet');
    await tester.pumpAndSettle();
    expect(h.path, '/wallet');
  });

  testWidgets('links the app does not open are ignored', (tester) async {
    final h = await _pump(tester, status: SessionStatus.authenticated);

    h.platform.send('killzone://login');
    h.platform.send('https://killzone.ir/blog/post');
    h.platform.send('killzone://admin');
    await tester.pumpAndSettle();

    expect(h.path, '/home');
    expect(h.container.read(deepLinkControllerProvider), isNull);
    expect(h.container.read(deepLinkControllerProvider.notifier).open(Uri.parse('killzone://login')), isFalse);
  });

  testWidgets('the same link twice does not stack the screen twice', (tester) async {
    final h = await _pump(tester, status: SessionStatus.authenticated);

    h.platform.send('killzone://room/42');
    await tester.pumpAndSettle();
    h.platform.send('killzone://room/42');
    await tester.pumpAndSettle();

    expect(h.path, '/room/42');
    h.router.pop();
    await tester.pumpAndSettle();
    expect(h.path, '/home');
  });
}
