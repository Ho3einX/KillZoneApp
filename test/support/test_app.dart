import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:killzone/app/providers.dart';
import 'package:killzone/core/network/api_client.dart';
import 'package:killzone/core/network/api_exception.dart';
import 'package:killzone/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_adapter.dart';

typedef AsyncFakeHandler = Future<ResponseBody> Function(RequestOptions options);

class AsyncFakeAdapter implements HttpClientAdapter {
  AsyncFakeAdapter(this.handler);

  final AsyncFakeHandler handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) {
    requests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}

  int count(String path) => requests.where((r) => r.path.endsWith(path)).length;
}

List<Override> apiOverrides(
  HttpClientAdapter adapter, {
  MemorySessionStore? store,
  void Function(ApiException reason)? onSessionExpired,
}) {
  final sessionStore = store ?? MemorySessionStore();
  return [
    sessionStoreProvider.overrideWithValue(sessionStore),
    apiClientProvider.overrideWithValue(
      ApiClient(
        baseUrl: 'http://killzone.test/api/v1',
        store: sessionStore,
        onSessionExpired: onSessionExpired ?? (_) {},
        adapter: adapter,
      ),
    ),
  ];
}

Widget kzTestApp({required GoRouter router}) {
  final material = KzTheme.material();
  return MaterialApp.router(
    routerConfig: router,
    debugShowCheckedModeBanner: false,
    locale: const Locale('fa', 'IR'),
    supportedLocales: const [Locale('fa', 'IR')],
    localizationsDelegates: FLocalizations.localizationsDelegates,
    theme: material,
    darkTheme: material,
    themeMode: ThemeMode.dark,
    builder: (context, child) => Directionality(
      textDirection: TextDirection.rtl,
      child: FTheme(
        data: KzTheme.forui(),
        child: FToaster(child: child ?? const SizedBox.shrink()),
      ),
    ),
  );
}

Future<ProviderContainer> pumpRoutes(
  WidgetTester tester, {
  required List<RouteBase> routes,
  required String initialLocation,
  required List<Override> overrides,
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final router = GoRouter(initialLocation: initialLocation, routes: routes);
  addTearDown(router.dispose);
  final container = ProviderContainer(overrides: overrides, retry: (_, _) => null);
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: kzTestApp(router: router),
    ),
  );
  await tester.pump();
  return container;
}

Future<void> pumpFor(WidgetTester tester, {int frames = 10}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> loadKzFonts() async {
  final loader = FontLoader(kzFont);
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    final bytes = File('assets/fonts/vazirmatn/Vazirmatn-$weight.ttf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}
