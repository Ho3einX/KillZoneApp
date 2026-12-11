import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';

/// Why an update download failed.
enum DownloadFailure { network, sizeMismatch, checksumMismatch, cancelled }

class ApkDownloadException implements Exception {
  const ApkDownloadException(this.failure);

  final DownloadFailure failure;

  @override
  String toString() => 'ApkDownloadException($failure)';
}

/// Downloads the update APK and checks it against the size and SHA-256 the
/// (pinned) API published, so a file swapped on the download host or a CDN is
/// never handed to the installer. Android additionally refuses an APK not
/// signed with the installed app's key.
abstract interface class ApkDownloader {
  Future<File> download({
    required String url,
    required File target,
    int? expectedSize,
    String? expectedSha256,
    void Function(int received, int? total)? onProgress,
    CancelToken? cancelToken,
  });
}

class DioApkDownloader implements ApkDownloader {
  DioApkDownloader([Dio? dio])
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 20),
              receiveTimeout: const Duration(minutes: 2),
              followRedirects: true,
              maxRedirects: 5,
            ),
          );

  final Dio _dio;

  @override
  Future<File> download({
    required String url,
    required File target,
    int? expectedSize,
    String? expectedSha256,
    void Function(int received, int? total)? onProgress,
    CancelToken? cancelToken,
  }) async {
    // An APK left by an earlier attempt (the user backed out of the installer)
    // is reused only when its checksum proves it is the published file.
    if (expectedSha256 != null && await target.exists() && await matches(target, expectedSize, expectedSha256)) {
      return target;
    }
    final part = File('${target.path}.part');
    if (await part.exists()) await part.delete();
    try {
      await _dio.download(
        url,
        part.path,
        cancelToken: cancelToken,
        deleteOnError: true,
        onReceiveProgress: (received, total) => onProgress?.call(received, total > 0 ? total : expectedSize),
      );
    } on DioException catch (e) {
      throw ApkDownloadException(e.type == DioExceptionType.cancel ? DownloadFailure.cancelled : DownloadFailure.network);
    }
    if (expectedSize != null && await part.length() != expectedSize) {
      await part.delete();
      throw const ApkDownloadException(DownloadFailure.sizeMismatch);
    }
    if (expectedSha256 != null && await sha256Of(part) != expectedSha256.toLowerCase()) {
      await part.delete();
      throw const ApkDownloadException(DownloadFailure.checksumMismatch);
    }
    if (await target.exists()) await target.delete();
    return part.rename(target.path);
  }

  static Future<String> sha256Of(File file) async => (await sha256.bind(file.openRead()).first).toString();

  static Future<bool> matches(File file, int? size, String? sha) async {
    if (size != null && await file.length() != size) return false;
    if (sha != null && await sha256Of(file) != sha.toLowerCase()) return false;
    return true;
  }
}
