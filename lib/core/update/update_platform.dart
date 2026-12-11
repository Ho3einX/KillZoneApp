import 'package:flutter/services.dart';

import 'app_update_models.dart';

/// Thrown by [UpdatePlatform.install] when the downloaded file is not a valid
/// update of this app (wrong package, not newer, unreadable).
class UpdateInstallException implements Exception {
  const UpdateInstallException(this.code, [this.message]);

  /// `invalid_apk`, `wrong_package`, `not_newer`, `no_permission` or `failed`.
  final String code;
  final String? message;

  @override
  String toString() => 'UpdateInstallException($code, $message)';
}

/// The Android side of the in-app updater (MainActivity, channel
/// `ir.killzone/app_update`). Platforms without it report [isSupported] false
/// and the updater stays off.
abstract interface class UpdatePlatform {
  /// The installed build, or null when updating in-app is not supported here.
  Future<InstalledApp?> installedApp();

  /// Whether Android lets this app open the package installer
  /// ("Install unknown apps" on Android 8+).
  Future<bool> canInstallPackages();

  /// Opens the system screen where the user allows installs from this app.
  Future<void> openInstallPermissionSettings();

  /// A private directory the installer can read the APK from.
  Future<String> downloadDirectory();

  /// Checks [apkPath] is a newer build of this same app and hands it to the
  /// system installer, which replaces the app in place and keeps its data.
  Future<void> install(String apkPath);
}

class MethodChannelUpdatePlatform implements UpdatePlatform {
  const MethodChannelUpdatePlatform([this._channel = const MethodChannel(channelName)]);

  static const channelName = 'ir.killzone/app_update';

  final MethodChannel _channel;

  @override
  Future<InstalledApp?> installedApp() async {
    try {
      final info = await _channel.invokeMapMethod<String, Object?>('installedApp');
      return info == null ? null : InstalledApp.fromJson(info);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<bool> canInstallPackages() async => await _channel.invokeMethod<bool>('canInstallPackages') ?? false;

  @override
  Future<void> openInstallPermissionSettings() => _channel.invokeMethod<void>('openInstallPermissionSettings');

  @override
  Future<String> downloadDirectory() async => (await _channel.invokeMethod<String>('downloadDirectory'))!;

  @override
  Future<void> install(String apkPath) async {
    try {
      await _channel.invokeMethod<void>('install', {'path': apkPath});
    } on PlatformException catch (e) {
      throw UpdateInstallException(e.code, e.message);
    }
  }
}
