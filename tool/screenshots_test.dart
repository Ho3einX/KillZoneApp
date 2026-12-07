@Tags(['live'])
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:killzone/app/app_shell.dart';
import 'package:killzone/app/providers.dart';
import 'package:killzone/app/session.dart';
import 'package:killzone/core/network/api_client.dart';
import 'package:killzone/core/storage/session_store.dart';
import 'package:killzone/features/auth/login_screen.dart';
import 'package:killzone/features/auth/otp_screen.dart';
import 'package:killzone/features/auth/splash_screen.dart';
import 'package:killzone/features/home/home_screen.dart';
import 'package:killzone/features/leaderboard/leaderboard_screen.dart';
import 'package:killzone/features/notifications/notifications_screen.dart';
import 'package:killzone/features/profile/profile_screen.dart';
import 'package:killzone/features/rooms/br_slot_grid.dart';
import 'package:killzone/features/rooms/lobby_screen.dart';
import 'package:killzone/features/rooms/room_detail_screen.dart';
import 'package:killzone/features/rooms/rooms_screen.dart';
import 'package:killzone/features/rooms/slot_teams_view.dart';
import 'package:killzone/features/wallet/wallet_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../test/support/test_app.dart';

final _baseUrl = Platform.environment['KZ_API_BASE_URL'] ?? 'http://127.0.0.1:8080/api/v1';
final _userFile = File(Platform.environment['KZ_SHOT_USER'] ?? '/workspace/work/kz/shot_user.json');
final _roomsFile = File(Platform.environment['KZ_SHOT_ROOMS'] ?? '/workspace/work/kz/shot_rooms.json');
const _outDir = 'docs/screenshots';
final _boundary = GlobalKey();

class _LiveQueueAdapter implements HttpClientAdapter {
  final _real = IOHttpClientAdapter();
  final _queue = <(RequestOptions, Stream<Uint8List>?, Completer<ResponseBody>)>[];

  bool get idle => _queue.isEmpty;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) {
    final completer = Completer<ResponseBody>();
    _queue.add((options, requestStream, completer));
    return completer.future;
  }

  Future<void> drain() async {
    while (_queue.isNotEmpty) {
      final batch = [..._queue];
      _queue.clear();
      for (final (options, stream, completer) in batch) {
        try {
          final res = await _real.fetch(options, stream, null);
          final bytes = await res.stream.fold<List<int>>([], (all, chunk) => all..addAll(chunk));
          completer.complete(ResponseBody.fromBytes(Uint8List.fromList(bytes), res.statusCode, headers: res.headers));
        } catch (e, st) {
          completer.completeError(e, st);
        }
      }
    }
  }

  @override
  void close({bool force = false}) => _real.close(force: force);
}

class _MemoryStore implements SessionStore {
  _MemoryStore(this.tokens);

  AuthTokens? tokens;

  @override
  Future<void> clearTokens() async => tokens = null;

  @override
  Future<String> deviceId() async => 'screenshot-device';

  @override
  Future<AuthTokens?> readTokens() async => tokens;

  @override
  Future<void> writeTokens(AuthTokens tokens) async => this.tokens = tokens;
}

class _BootingSession extends SessionController {
  @override
  Future<void> bootstrap() async {}
}

late _LiveQueueAdapter _adapter;
late _MemoryStore _store;
late String _roomId;
late String _lobbyRoomId;
late String _brRoomId;

Future<void> _loadFonts() async {
  await loadKzFonts();
  final icons = FontLoader('packages/cupertino_icons/CupertinoIcons')
    ..addFont(rootBundle.load('packages/cupertino_icons/assets/CupertinoIcons.ttf'));
  await icons.load();
  final lucide = FontLoader('packages/forui_lucide/ForuiLucideIcons')
    ..addFont(rootBundle.load('packages/forui_lucide/assets/lucide.ttf'));
  await lucide.load();
}

GoRouter _router(String location, Map<String, Widget Function(GoRouterState s)> pages) {
  const branches = ['/home', '/rooms', '/leaderboard', '/wallet', '/notifications', '/profile'];
  final screens = <String, Widget>{
    '/home': const HomeScreen(),
    '/rooms': const RoomsScreen(),
    '/leaderboard': const LeaderboardScreen(),
    '/wallet': const WalletScreen(),
    '/notifications': const NotificationsScreen(),
    '/profile': const ProfileScreen(),
  };
  return GoRouter(
    initialLocation: location,
    routes: [
      for (final entry in pages.entries) GoRoute(path: entry.key, builder: (_, s) => entry.value(s)),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          for (final path in branches)
            StatefulShellBranch(
              routes: [GoRoute(path: path, builder: (_, _) => screens[path]!)],
            ),
        ],
      ),
    ],
  );
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 40; i++) {
    await tester.runAsync(_adapter.drain);
    await tester.pump(const Duration(milliseconds: 100));
    if (_adapter.idle && i > 12) break;
  }
}

Future<void> _precacheImages(WidgetTester tester) async {
  await tester.runAsync(() async {
    final context = tester.element(find.byKey(_boundary));
    await precacheImage(const AssetImage('assets/images/background/pattern.webp'), context);
    for (final element in find.byType(Image).evaluate()) {
      await precacheImage((element.widget as Image).image, element);
    }
  });
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> _capture(WidgetTester tester, String name) async {
  await _precacheImages(tester);
  await tester.pump(const Duration(milliseconds: 600));
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_boundary));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 3);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_outDir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
  expect(tester.takeException(), isNull);
}

Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  await tester.runAsync(() => Scrollable.ensureVisible(tester.element(target)));
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _pumpScreen(
  WidgetTester tester,
  String location, {
  Map<String, Widget Function(GoRouterState s)> pages = const {},
  bool booting = false,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final router = _router(location, pages);
  addTearDown(router.dispose);
  final api = ApiClient(baseUrl: _baseUrl, store: _store, onSessionExpired: (_) {}, adapter: _adapter);
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      sessionStoreProvider.overrideWithValue(_store),
      apiClientProvider.overrideWithValue(api),
      if (booting) sessionProvider.overrideWith(_BootingSession.new),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _boundary,
      child: UncontrolledProviderScope(
        container: container,
        child: kzTestApp(router: router),
      ),
    ),
  );
  await _settle(tester);
}

void main() {
  setUpAll(() async {
    HttpOverrides.global = null;
    await _loadFonts();
    final user = jsonDecode(_userFile.readAsStringSync()) as Map<String, Object?>;
    final roomsJson = jsonDecode(_roomsFile.readAsStringSync()) as Map<String, Object?>;
    final rooms = roomsJson['rooms']! as List<Object?>;
    _roomId = rooms.last!.toString();
    _lobbyRoomId = (Platform.environment['KZ_SHOT_LOBBY'] ?? roomsJson['lobby'] ?? rooms[1]!).toString();
    _brRoomId = (Platform.environment['KZ_SHOT_BR'] ?? roomsJson['br'] ?? rooms.first!).toString();
    _store = _MemoryStore(
      AuthTokens(
        accessToken: 'expired',
        refreshToken: user['refresh']! as String,
        sessionId: '',
        accessExpiresAt: DateTime.utc(2000),
      ),
    );
    _adapter = _LiveQueueAdapter();
  });

  tearDownAll(() {
    final refresh = _store.tokens?.refreshToken;
    if (refresh == null) return;
    final user = jsonDecode(_userFile.readAsStringSync()) as Map<String, Object?>;
    _userFile.writeAsStringSync(jsonEncode({...user, 'refresh': refresh}));
  });

  testWidgets('01 splash', (tester) async {
    await _pumpScreen(tester, '/splash', pages: {'/splash': (_) => const SplashScreen()}, booting: true);
    await _capture(tester, '01_splash');
  });

  testWidgets('02 login', (tester) async {
    await _pumpScreen(tester, '/login', pages: {'/login': (_) => const LoginScreen()});
    await tester.enterText(find.byType(EditableText), 'arman.player@gmail.com');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await _capture(tester, '02_login');
  });

  testWidgets('03 otp', (tester) async {
    await _pumpScreen(tester, '/otp', pages: {'/otp': (_) => const OtpScreen(email: 'arman.player@gmail.com')});
    await tester.enterText(find.byType(EditableText), '4821');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await _capture(tester, '03_otp');
  });

  testWidgets('04 home', (tester) async {
    await _pumpScreen(tester, '/home');
    await _capture(tester, '04_home');
  });

  testWidgets('05 rooms', (tester) async {
    await _pumpScreen(tester, '/rooms');
    await _capture(tester, '05_rooms');
  });

  testWidgets('06 room detail', (tester) async {
    await _pumpScreen(tester, '/room', pages: {'/room': (_) => RoomDetailScreen(roomId: _roomId)});
    await _capture(tester, '06_room_detail');
  });

  testWidgets('07 wallet', (tester) async {
    await _pumpScreen(tester, '/wallet');
    await _capture(tester, '07_wallet');
  });

  testWidgets('08 profile', (tester) async {
    await _pumpScreen(tester, '/profile');
    await _capture(tester, '08_profile');
  });

  testWidgets('09 seat picker', (tester) async {
    await _pumpScreen(tester, '/lobby', pages: {'/lobby': (_) => LobbyScreen(roomId: _lobbyRoomId)});
    await _scrollTo(tester, find.byType(SlotTeamsView));
    await _capture(tester, '09_seat_picker');
  });

  testWidgets('10 br slots', (tester) async {
    await _pumpScreen(tester, '/lobby', pages: {'/lobby': (_) => LobbyScreen(roomId: _brRoomId)});
    await _scrollTo(tester, find.byType(BrSlotGrid));
    await _capture(tester, '10_br_slots');
  });
}
