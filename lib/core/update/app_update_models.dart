import '../network/json.dart';

/// The build installed on this device, as Android reports it.
class InstalledApp {
  const InstalledApp({required this.packageName, required this.versionName, required this.buildNumber});

  factory InstalledApp.fromJson(JsonMap json) => InstalledApp(
    packageName: asString(json['package_name']),
    versionName: asString(json['version_name']),
    buildNumber: asInt(json['build_number']),
  );

  final String packageName;
  final String versionName;

  /// Android `versionCode`: what the server compares against.
  final int buildNumber;
}

/// One published build of the app.
class AppRelease {
  const AppRelease({
    required this.id,
    required this.versionName,
    required this.buildNumber,
    required this.isMandatory,
    required this.releaseNotes,
    required this.downloadUrl,
    this.title,
    this.minSupportedBuild,
    this.fileSize,
    this.sha256,
    this.publishedAt,
  });

  factory AppRelease.fromJson(JsonMap json) => AppRelease(
    id: asString(json['id']),
    versionName: asString(json['version_name']),
    buildNumber: asInt(json['build_number']),
    isMandatory: asBool(json['is_mandatory']),
    releaseNotes: asString(json['release_notes']),
    downloadUrl: asString(json['download_url']),
    title: asStringOrNull(json['title']),
    minSupportedBuild: asIntOrNull(json['min_supported_build']),
    fileSize: asIntOrNull(json['file_size']),
    sha256: asStringOrNull(json['sha256'])?.toLowerCase(),
    publishedAt: asDate(json['published_at']),
  );

  final String id;
  final String versionName;
  final int buildNumber;
  final bool isMandatory;
  final String releaseNotes;
  final String downloadUrl;
  final String? title;
  final int? minSupportedBuild;
  final int? fileSize;
  final String? sha256;
  final DateTime? publishedAt;
}

/// The notes of one release the device skipped.
class ChangelogEntry {
  const ChangelogEntry({
    required this.versionName,
    required this.buildNumber,
    required this.releaseNotes,
    required this.isMandatory,
    this.title,
    this.publishedAt,
  });

  factory ChangelogEntry.fromJson(JsonMap json) => ChangelogEntry(
    versionName: asString(json['version_name']),
    buildNumber: asInt(json['build_number']),
    releaseNotes: asString(json['release_notes']),
    isMandatory: asBool(json['is_mandatory']),
    title: asStringOrNull(json['title']),
    publishedAt: asDate(json['published_at']),
  );

  final String versionName;
  final int buildNumber;
  final String releaseNotes;
  final bool isMandatory;
  final String? title;
  final DateTime? publishedAt;
}

/// Answer of `GET /app/update`.
class UpdateCheck {
  const UpdateCheck({
    required this.updateAvailable,
    required this.mandatory,
    required this.currentBuild,
    this.latest,
    this.changelog = const [],
  });

  factory UpdateCheck.fromJson(JsonMap json) => UpdateCheck(
    updateAvailable: asBool(json['update_available']),
    mandatory: asBool(json['mandatory']),
    currentBuild: asInt(json['current_build']),
    latest: asMapOrNull(json['latest']) == null ? null : AppRelease.fromJson(asMap(json['latest'])),
    changelog: mapList(json['changelog'], ChangelogEntry.fromJson),
  );

  final bool updateAvailable;
  final bool mandatory;
  final int currentBuild;
  final AppRelease? latest;

  /// Every release newer than the installed one, newest first.
  final List<ChangelogEntry> changelog;
}
