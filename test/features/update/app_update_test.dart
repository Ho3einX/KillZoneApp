import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:killzone/core/update/apk_downloader.dart';
import 'package:killzone/core/update/app_update_models.dart';
import 'package:killzone/core/update/update_platform.dart';
import 'package:killzone/features/update/update_controller.dart';
import 'package:killzone/features/update/update_gate.dart';
import 'package:killzone/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_adapter.dart';
import '../../support/test_app.dart';

class FakePlatform implements UpdatePlatform {
  FakePlatform({this.build = 10, this.canInstall = true});

  int build;
  bool canInstall;
  int settingsOpened = 0;
  final installed = <String>[];
  UpdateInstallException? installError;

  @override
  Future<InstalledApp?> installedApp() async =>
      InstalledApp(packageName: 'ir.killzone.killzone', versionName: '1.0.$build', buildNumber: build);

  @override
  Future<bool> canInstallPackages() async => canInstall;

  @override
  Future<void> openInstallPermissionSettings() async => settingsOpened++;

  @override
  Future<String> downloadDirectory() async => Directory.systemTemp.path;

  @override
  Future<void> install(String apkPath) async {
    if (installError != null) throw installError!;
    installed.add(apkPath);
  }
}

class FakeDownloader implements ApkDownloader {
  DownloadFailure? failWith;
  final urls = <String>[];

  @override
  Future<File> download({
    required String url,
    required File target,
    int? expectedSize,
    String? expectedSha256,
    void Function(int received, int? total)? onProgress,
    CancelToken? cancelToken,
  }) async {
    urls.add(url);
    onProgress?.call(50, 100);
    if (failWith != null) throw ApkDownloadException(failWith!);
    return target;
  }
}

class MemoryPrefs implements UpdatePrefs {
  int? value;

  @override
  Future<int?> dismissedBuild() async => value;

  @override
  Future<void> setDismissedBuild(int? build) async => value = build;
}

Map<String, Object?> release({int build = 12, bool mandatory = false, int? size = 31457280, String? sha}) => {
  'id': 'r-$build',
  'platform': 'android',
  'version_name': '1.2.$build',
  'build_number': build,
  'min_supported_build': null,
  'is_mandatory': mandatory,
  'title': 'فصل جدید',
  'release_notes': '• جدول امتیازات جدید\n• رفع اشکال‌ها',
  'download_url': 'https://dl.killzone.test/killzone-$build.apk',
  'file_size': size,
  'sha256': sha,
  'published_at': '2026-12-11T11:00:00Z',
};

Map<String, Object?> checkJson({bool available = true, bool mandatory = false, int current = 10}) => {
  'update_available': available,
  'mandatory': mandatory,
  'current_build': current,
  'latest': release(mandatory: mandatory),
  'changelog': available
      ? [
          {'version_name': '1.2.12', 'build_number': 12, 'title': 'فصل جدید', 'release_notes': 'دوازده', 'is_mandatory': mandatory, 'published_at': '2026-12-11T11:00:00Z'},
          {'version_name': '1.1.11', 'build_number': 11, 'title': null, 'release_notes': 'یازده', 'is_mandatory': false, 'published_at': '2026-12-01T11:00:00Z'},
        ]
      : [],
};

void main() {
  late FakePlatform platform;
  late FakeDownloader downloader;
  late MemoryPrefs prefs;
  late FakeAdapter adapter;
  Map<String, Object?> response = checkJson();

  ProviderContainer container() {
    adapter = FakeAdapter((o) => jsonBody(200, ok(response)));
    final c = ProviderContainer(
      overrides: [
        ...apiOverrides(adapter),
        updatePlatformProvider.overrideWithValue(platform),
        apkDownloaderProvider.overrideWithValue(downloader),
        updatePrefsProvider.overrideWithValue(prefs),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  setUp(() {
    platform = FakePlatform();
    downloader = FakeDownloader();
    prefs = MemoryPrefs();
    response = checkJson();
  });

  test('parses the update check', () {
    final c = UpdateCheck.fromJson(checkJson(mandatory: true));
    expect(c.updateAvailable, isTrue);
    expect(c.mandatory, isTrue);
    expect(c.latest!.buildNumber, 12);
    expect(c.latest!.fileSize, 31457280);
    expect(c.changelog.map((e) => e.buildNumber), [12, 11]);
  });

  test('sends the installed build and platform, unauthenticated', () async {
    final c = container();
    await c.read(updateControllerProvider.notifier).checkForUpdate();
    final req = adapter.requests.single;
    expect(req.path, '/app/update');
    expect(req.queryParameters, {'platform': 'android', 'build': 10});
    expect(req.headers['Authorization'], isNull);
    final s = c.read(updateControllerProvider);
    expect(s.phase, UpdatePhase.available);
    expect(s.showPrompt, isTrue);
    expect(s.mandatory, isFalse);
  });

  test('up to date shows nothing', () async {
    response = checkJson(available: false);
    final c = container();
    await c.read(updateControllerProvider.notifier).checkForUpdate();
    expect(c.read(updateControllerProvider).phase, UpdatePhase.upToDate);
    expect(c.read(updateControllerProvider).showPrompt, isFalse);
  });

  test('an optional update can be postponed; a manual check offers it again', () async {
    final c = container();
    final ctl = c.read(updateControllerProvider.notifier);
    await ctl.checkForUpdate();
    await ctl.postpone();
    expect(prefs.value, 12);
    expect(c.read(updateControllerProvider).showPrompt, isFalse);

    // Relaunch: still postponed.
    final c2 = container();
    await c2.read(updateControllerProvider.notifier).checkForUpdate();
    expect(c2.read(updateControllerProvider).showPrompt, isFalse);

    await c2.read(updateControllerProvider.notifier).checkForUpdate(manual: true);
    expect(c2.read(updateControllerProvider).showPrompt, isTrue);
    expect(prefs.value, isNull);
  });

  test('a mandatory update cannot be postponed', () async {
    response = checkJson(mandatory: true);
    prefs.value = 12;
    final c = container();
    final ctl = c.read(updateControllerProvider.notifier);
    await ctl.checkForUpdate();
    await ctl.postpone();
    final s = c.read(updateControllerProvider);
    expect(s.mandatory, isTrue);
    expect(s.showPrompt, isTrue, reason: 'a dismissed build never hides a mandatory update');
  });

  test('downloads and hands the APK to the installer', () async {
    final c = container();
    final ctl = c.read(updateControllerProvider.notifier);
    await ctl.checkForUpdate();
    await ctl.startUpdate();
    expect(downloader.urls, ['https://dl.killzone.test/killzone-12.apk']);
    expect(platform.installed.single, endsWith('killzone-12.apk'));
    expect(c.read(updateControllerProvider).phase, UpdatePhase.installing);

    // Back from the installer without installing: offered again.
    await ctl.onResumed();
    expect(c.read(updateControllerProvider).phase, UpdatePhase.available);
  });

  test('asks for the install permission first, then continues on resume', () async {
    platform.canInstall = false;
    final c = container();
    final ctl = c.read(updateControllerProvider.notifier);
    await ctl.checkForUpdate();
    await ctl.startUpdate();
    expect(c.read(updateControllerProvider).phase, UpdatePhase.needsPermission);
    expect(platform.settingsOpened, 1);
    expect(downloader.urls, isEmpty);

    platform.canInstall = true;
    await ctl.onResumed();
    expect(platform.installed, hasLength(1));
  });

  test('a checksum mismatch fails with a Persian message and installs nothing', () async {
    downloader.failWith = DownloadFailure.checksumMismatch;
    final c = container();
    final ctl = c.read(updateControllerProvider.notifier);
    await ctl.checkForUpdate();
    await ctl.startUpdate();
    final s = c.read(updateControllerProvider);
    expect(s.phase, UpdatePhase.failed);
    expect(s.error, contains('یکسان نیست'));
    expect(platform.installed, isEmpty);
    expect(s.showPrompt, isTrue, reason: 'the user can retry');
  });

  test('installer rejection (not newer) is reported', () async {
    platform.installError = const UpdateInstallException('not_newer');
    final c = container();
    final ctl = c.read(updateControllerProvider.notifier);
    await ctl.checkForUpdate();
    await ctl.startUpdate();
    expect(c.read(updateControllerProvider).phase, UpdatePhase.failed);
  });

  test('without the Android channel the updater stays off', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const p = MethodChannelUpdatePlatform(MethodChannel('ir.killzone/app_update_missing'));
    expect(await p.installedApp(), isNull);
  });

  group('downloader', () {
    test('verifies size and sha256', () async {
      final dir = await Directory.systemTemp.createTemp('kz-dl');
      addTearDown(() => dir.delete(recursive: true));
      final bytes = List<int>.generate(1000, (i) => i % 256);
      final dio = Dio()..httpClientAdapter = FakeAdapter((o) => ResponseBody.fromBytes(bytes, 200));
      final dl = DioApkDownloader(dio);
      final src = File('${dir.path}/src')..writeAsBytesSync(bytes);
      final sha = await DioApkDownloader.sha256Of(src);

      final ok = await dl.download(url: 'https://x.test/a.apk', target: File('${dir.path}/a.apk'), expectedSize: 1000, expectedSha256: sha);
      expect(ok.lengthSync(), 1000);
      expect(File('${dir.path}/a.apk.part').existsSync(), isFalse);

      await expectLater(
        dl.download(url: 'https://x.test/b.apk', target: File('${dir.path}/b.apk'), expectedSha256: 'a' * 64),
        throwsA(isA<ApkDownloadException>().having((e) => e.failure, 'failure', DownloadFailure.checksumMismatch)),
      );
      expect(File('${dir.path}/b.apk').existsSync(), isFalse);
      await expectLater(
        dl.download(url: 'https://x.test/c.apk', target: File('${dir.path}/c.apk'), expectedSize: 999),
        throwsA(isA<ApkDownloadException>().having((e) => e.failure, 'failure', DownloadFailure.sizeMismatch)),
      );
    });
  });

  group('gate', () {
    setUpAll(loadKzFonts);

    Future<void> pumpGate(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      adapter = FakeAdapter((o) => jsonBody(200, ok(response)));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...apiOverrides(adapter),
            updatePlatformProvider.overrideWithValue(platform),
            apkDownloaderProvider.overrideWithValue(downloader),
            updatePrefsProvider.overrideWithValue(prefs),
          ],
          child: MaterialApp(
            theme: KzTheme.material(),
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: UpdateGate(child: Scaffold(body: Center(child: Text('home')))),
            ),
          ),
        ),
      );
      await pumpFor(tester);
    }

    testWidgets('optional update: sheet with notes and Later', (tester) async {
      await pumpGate(tester);
      expect(find.byKey(const ValueKey('update-optional')), findsOneWidget);
      expect(find.textContaining('دوازده'), findsOneWidget);
      expect(find.textContaining('یازده'), findsOneWidget);
      expect(find.textContaining('۳۰ مگابایت'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('update-later')));
      await pumpFor(tester);
      expect(find.byKey(const ValueKey('update-optional')), findsNothing);
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets('mandatory update: full screen, no Later', (tester) async {
      response = checkJson(mandatory: true);
      await pumpGate(tester);
      expect(find.byKey(const ValueKey('update-mandatory')), findsOneWidget);
      expect(find.text('اجباری'), findsOneWidget);
      expect(find.byKey(const ValueKey('update-later')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('update-start')));
      await pumpFor(tester);
      expect(platform.installed, hasLength(1));
      expect(tester.takeException(), isNull);
    });
  });
}
