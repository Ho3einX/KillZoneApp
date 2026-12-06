import '../../core/network/json.dart';

class SystemInfo {
  const SystemInfo({
    required this.name,
    required this.maintenance,
    required this.modules,
    required this.avatars,
    required this.supportEmail,
    this.serverTime,
  });

  factory SystemInfo.fromJson(JsonMap json) {
    final modules = <String, bool>{};
    asMap(json['modules']).forEach((key, value) => modules[key] = asBool(value));
    return SystemInfo(
      name: asString(json['name'], 'KILLZONE'),
      maintenance: asBool(json['maintenance']),
      modules: modules,
      avatars: asList(json['avatars']).map((e) => e.toString()).toList(growable: false),
      supportEmail: asString(json['support_email']),
      serverTime: asDate(json['server_time']),
    );
  }

  final String name;
  final bool maintenance;
  final Map<String, bool> modules;
  final List<String> avatars;
  final String supportEmail;
  final DateTime? serverTime;

  bool module(String key) => modules[key] ?? true;
}

class Badge {
  const Badge({required this.id, required this.name, this.description, this.imageFileId, this.grantedAt});

  factory Badge.fromJson(JsonMap json) => Badge(
    id: asString(json['id']),
    name: asString(json['name']),
    description: asStringOrNull(json['description']),
    imageFileId: asStringOrNull(json['image_file_id']),
    grantedAt: asDate(json['granted_at']),
  );

  final String id;
  final String name;
  final String? description;
  final String? imageFileId;
  final DateTime? grantedAt;
}

class BannerAction {
  const BannerAction({required this.type, this.value});

  factory BannerAction.fromJson(JsonMap json) =>
      BannerAction(type: asString(json['type'], 'none'), value: asStringOrNull(json['value']));

  final String type;
  final String? value;
}

class HomeBanner {
  const HomeBanner({required this.id, required this.title, required this.action, this.description, this.imageFileId});

  factory HomeBanner.fromJson(JsonMap json) => HomeBanner(
    id: asString(json['id']),
    title: asString(json['title']),
    description: asStringOrNull(json['description']),
    imageFileId: asStringOrNull(json['image_file_id']),
    action: BannerAction.fromJson(asMap(json['action'])),
  );

  final String id;
  final String title;
  final String? description;
  final String? imageFileId;
  final BannerAction action;
}

class Announcement {
  const Announcement({required this.id, required this.title, required this.body, this.imageFileId, this.createdAt});

  factory Announcement.fromJson(JsonMap json) => Announcement(
    id: asString(json['id']),
    title: asString(json['title']),
    body: asString(json['body']),
    imageFileId: asStringOrNull(json['image_file_id']),
    createdAt: asDate(json['created_at']),
  );

  final String id;
  final String title;
  final String body;
  final String? imageFileId;
  final DateTime? createdAt;
}

class DeviceSession {
  const DeviceSession({
    required this.id,
    required this.current,
    this.deviceName,
    this.os,
    this.osVersion,
    this.appVersion,
    this.lastIp,
    this.loginAt,
    this.lastActiveAt,
  });

  factory DeviceSession.fromJson(JsonMap json) => DeviceSession(
    id: asString(json['id']),
    current: asBool(json['current']),
    deviceName: asStringOrNull(json['device_name']),
    os: asStringOrNull(json['os']),
    osVersion: asStringOrNull(json['os_version']),
    appVersion: asStringOrNull(json['app_version']),
    lastIp: asStringOrNull(json['last_ip']),
    loginAt: asDate(json['login_at']),
    lastActiveAt: asDate(json['last_active_at']),
  );

  final String id;
  final bool current;
  final String? deviceName;
  final String? os;
  final String? osVersion;
  final String? appVersion;
  final String? lastIp;
  final DateTime? loginAt;
  final DateTime? lastActiveAt;

  String get title {
    final parts = [
      if (os != null && os!.isNotEmpty) os!,
      if (deviceName != null && deviceName!.isNotEmpty) deviceName!,
    ];
    return parts.isEmpty ? 'دستگاه ناشناس' : parts.join(' · ');
  }
}

class SessionList {
  const SessionList({required this.items, required this.canRevokeOthers, this.canRevokeOthersAt});

  factory SessionList.fromJson(JsonMap json) => SessionList(
    items: mapList(json['items'], DeviceSession.fromJson),
    canRevokeOthers: asBool(json['can_revoke_others']),
    canRevokeOthersAt: asDate(json['can_revoke_others_at']),
  );

  final List<DeviceSession> items;
  final bool canRevokeOthers;
  final DateTime? canRevokeOthersAt;
}

class UploadedFile {
  const UploadedFile({required this.id, required this.purpose, required this.mime, required this.sizeBytes});

  factory UploadedFile.fromJson(JsonMap json) => UploadedFile(
    id: asString(json['id']),
    purpose: asString(json['purpose']),
    mime: asString(json['mime']),
    sizeBytes: asInt(json['size_bytes']),
  );

  final String id;
  final String purpose;
  final String mime;
  final int sizeBytes;
}
