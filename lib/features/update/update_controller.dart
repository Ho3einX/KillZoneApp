import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../app/providers.dart';
import '../../core/network/api_exception.dart';
import '../../core/storage/session_store.dart';
import '../../core/update/apk_downloader.dart';
import '../../core/update/app_update_models.dart';
import '../../core/update/update_platform.dart';
import '../../data/repositories/app_update_repository.dart';

enum UpdatePhase {
  /// Not checked yet, or in-app updates are not supported on this platform.
  idle,
  checking,
  upToDate,

  /// A newer build is published; the user has not started it yet.
  available,

  /// Android needs "Install unknown apps" allowed for KILLZONE first.
  needsPermission,
  downloading,

  /// Downloaded and verified; the system installer is (or was) open.
  installing,
  failed,
}

class UpdateState {
  const UpdateState({
    this.phase = UpdatePhase.idle,
    this.installed,
    this.check,
    this.received = 0,
    this.total,
    this.error,
    this.dismissedBuild,
    this.lastCheckedAt,
  });

  final UpdatePhase phase;
  final InstalledApp? installed;
  final UpdateCheck? check;
  final int received;
  final int? total;

  /// Persian message for [UpdatePhase.failed].
  final String? error;

  /// Optional build the user chose "Later" for; it is not offered again
  /// automatically (a manual check still shows it).
  final int? dismissedBuild;
  final DateTime? lastCheckedAt;

  AppRelease? get latest => check?.latest;
  bool get updateAvailable => check?.updateAvailable == true && latest != null;
  bool get mandatory => updateAvailable && check!.mandatory;
  double? get progress => total == null || total == 0 ? null : (received / total!).clamp(0, 1).toDouble();
  bool get busy => phase == UpdatePhase.downloading || phase == UpdatePhase.checking;

  /// Whether the update panel should be on screen.
  bool get showPrompt =>
      updateAvailable && (mandatory || dismissedBuild != latest!.buildNumber) && phase != UpdatePhase.upToDate;

  UpdateState copyWith({
    UpdatePhase? phase,
    InstalledApp? installed,
    UpdateCheck? check,
    int? received,
    int? Function()? total,
    String? Function()? error,
    int? Function()? dismissedBuild,
    DateTime? lastCheckedAt,
  }) => UpdateState(
    phase: phase ?? this.phase,
    installed: installed ?? this.installed,
    check: check ?? this.check,
    received: received ?? this.received,
    total: total == null ? this.total : total(),
    error: error == null ? this.error : error(),
    dismissedBuild: dismissedBuild == null ? this.dismissedBuild : dismissedBuild(),
    lastCheckedAt: lastCheckedAt ?? this.lastCheckedAt,
  );
}

/// Remembers the optional build the user postponed.
abstract interface class UpdatePrefs {
  Future<int?> dismissedBuild();
  Future<void> setDismissedBuild(int? build);
}

class SecureUpdatePrefs implements UpdatePrefs {
  SecureUpdatePrefs([FlutterSecureStorage? storage]) : _storage = storage ?? kSecureStorage;

  static const _key = 'kz.update_dismissed_build';
  final FlutterSecureStorage _storage;

  @override
  Future<int?> dismissedBuild() async {
    try {
      return int.tryParse(await _storage.read(key: _key) ?? '');
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> setDismissedBuild(int? build) async {
    try {
      if (build == null) {
        await _storage.delete(key: _key);
      } else {
        await _storage.write(key: _key, value: '$build');
      }
    } catch (_) {
      // Not remembering a postponed update only means it is offered again.
    }
  }
}

final updatePlatformProvider = Provider<UpdatePlatform>((ref) => const MethodChannelUpdatePlatform());
final apkDownloaderProvider = Provider<ApkDownloader>((ref) => DioApkDownloader());
final updatePrefsProvider = Provider<UpdatePrefs>((ref) => SecureUpdatePrefs());
final appUpdateRepositoryProvider = Provider((ref) => AppUpdateRepository(ref.watch(apiClientProvider)));

final updateControllerProvider = NotifierProvider<UpdateController, UpdateState>(UpdateController.new);

class UpdateController extends Notifier<UpdateState> {
  /// Automatic re-checks (app back in the foreground) wait at least this long.
  static const recheckAfter = Duration(minutes: 30);

  CancelToken? _cancel;
  bool _resumeAfterPermission = false;

  UpdatePlatform get _platform => ref.read(updatePlatformProvider);

  @override
  UpdateState build() {
    ref.onDispose(() => _cancel?.cancel());
    return const UpdateState();
  }

  /// Asks the server whether a newer build exists. [manual] checks (from
  /// Settings) ignore the throttle and a postponed optional update.
  Future<void> checkForUpdate({bool manual = false}) async {
    if (state.busy || state.phase == UpdatePhase.installing && !manual) return;
    final last = state.lastCheckedAt;
    if (!manual && last != null && DateTime.now().difference(last) < recheckAfter && !state.mandatory) return;
    final installed = state.installed ?? await _platform.installedApp();
    if (installed == null) return; // Not Android: no in-app updates.
    state = state.copyWith(phase: UpdatePhase.checking, installed: installed, error: () => null);
    try {
      final check = await ref.read(appUpdateRepositoryProvider).check(build: installed.buildNumber);
      var dismissed = await ref.read(updatePrefsProvider).dismissedBuild();
      if (manual && dismissed != null) {
        dismissed = null;
        await ref.read(updatePrefsProvider).setDismissedBuild(null);
      }
      final available = check.updateAvailable && check.latest != null;
      state = UpdateState(
        phase: available ? UpdatePhase.available : UpdatePhase.upToDate,
        installed: installed,
        check: check,
        dismissedBuild: dismissed,
        lastCheckedAt: DateTime.now(),
      );
    } on ApiException catch (e) {
      // A failed automatic check stays silent; the next resume retries.
      state = state.copyWith(
        phase: manual ? UpdatePhase.failed : (state.updateAvailable ? UpdatePhase.available : UpdatePhase.idle),
        error: () => manual ? e.message : null,
      );
    }
  }

  /// "Later" on an optional update.
  Future<void> postpone() async {
    final latest = state.latest;
    if (latest == null || state.mandatory || state.phase == UpdatePhase.downloading) return;
    await ref.read(updatePrefsProvider).setDismissedBuild(latest.buildNumber);
    state = state.copyWith(dismissedBuild: () => latest.buildNumber);
  }

  /// Downloads, verifies and installs the latest build.
  Future<void> startUpdate() async {
    final latest = state.latest;
    if (latest == null || state.phase == UpdatePhase.downloading) return;
    if (!await _platform.canInstallPackages()) {
      _resumeAfterPermission = true;
      state = state.copyWith(phase: UpdatePhase.needsPermission, error: () => null);
      await _platform.openInstallPermissionSettings();
      return;
    }
    _resumeAfterPermission = false;
    state = state.copyWith(phase: UpdatePhase.downloading, received: 0, total: () => latest.fileSize, error: () => null);
    final cancel = _cancel = CancelToken();
    try {
      final dir = await _platform.downloadDirectory();
      final apk = await ref
          .read(apkDownloaderProvider)
          .download(
            url: latest.downloadUrl,
            target: File('$dir${Platform.pathSeparator}killzone-${latest.buildNumber}.apk'),
            expectedSize: latest.fileSize,
            expectedSha256: latest.sha256,
            cancelToken: cancel,
            onProgress: (received, total) => state = state.copyWith(received: received, total: () => total),
          );
      state = state.copyWith(phase: UpdatePhase.installing);
      await _platform.install(apk.path);
    } on ApkDownloadException catch (e) {
      if (e.failure == DownloadFailure.cancelled) {
        state = state.copyWith(phase: UpdatePhase.available, received: 0);
        return;
      }
      _fail(switch (e.failure) {
        DownloadFailure.checksumMismatch || DownloadFailure.sizeMismatch =>
          'فایل دریافت‌شده با نسخهٔ منتشرشده یکسان نیست. دوباره تلاش کنید.',
        _ => 'دانلود به‌روزرسانی انجام نشد. اتصال اینترنت را بررسی کنید و دوباره تلاش کنید.',
      });
    } on UpdateInstallException catch (e) {
      _fail(switch (e.code) {
        'no_permission' => 'برای نصب، اجازهٔ «نصب برنامه‌های ناشناس» را به KILLZONE بدهید.',
        'wrong_package' || 'not_newer' || 'invalid_apk' => 'فایل به‌روزرسانی معتبر نیست. لطفاً با پشتیبانی تماس بگیرید.',
        _ => 'باز کردن نصب‌کنندهٔ اندروید ممکن نشد. دوباره تلاش کنید.',
      });
    } catch (_) {
      _fail('به‌روزرسانی انجام نشد. دوباره تلاش کنید.');
    } finally {
      if (identical(_cancel, cancel)) _cancel = null;
    }
  }

  void cancelDownload() => _cancel?.cancel();

  /// The app came back to the foreground: continue after the user allowed
  /// installs, or re-check (throttled).
  Future<void> onResumed() async {
    if (_resumeAfterPermission && state.phase == UpdatePhase.needsPermission) {
      if (await _platform.canInstallPackages()) {
        await startUpdate();
      }
      return;
    }
    if (state.phase == UpdatePhase.installing) {
      // Back from the installer without updating (we would have been restarted).
      state = state.copyWith(phase: UpdatePhase.available);
      return;
    }
    await checkForUpdate();
  }

  void _fail(String message) => state = state.copyWith(phase: UpdatePhase.failed, error: () => message);
}
