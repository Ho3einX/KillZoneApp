import '../../core/network/json.dart';

class DeepLink {
  const DeepLink({required this.type, this.id});

  factory DeepLink.fromJson(JsonMap json) => DeepLink(type: asString(json['type']), id: asStringOrNull(json['id']));

  final String type;
  final String? id;
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.read,
    this.deepLink,
    this.createdAt,
  });

  factory AppNotification.fromJson(JsonMap json) => AppNotification(
    id: asInt(json['id']),
    type: asString(json['type']),
    title: asString(json['title']),
    body: asString(json['body']),
    read: asBool(json['read']),
    deepLink: asMapOrNull(json['deep_link']) == null ? null : DeepLink.fromJson(asMap(json['deep_link'])),
    createdAt: asDate(json['created_at']),
  );

  final int id;
  final String type;
  final String title;
  final String body;
  final bool read;
  final DeepLink? deepLink;
  final DateTime? createdAt;

  AppNotification markRead() => AppNotification(
    id: id,
    type: type,
    title: title,
    body: body,
    read: true,
    deepLink: deepLink,
    createdAt: createdAt,
  );
}

class UnreadCount {
  const UnreadCount({required this.count, required this.pollAfter});

  factory UnreadCount.fromJson(JsonMap json) => UnreadCount(
    count: asInt(json['unread_count']),
    pollAfter: Duration(seconds: asInt(json['poll_after_seconds'], 30).clamp(15, 600)),
  );

  final int count;
  final Duration pollAfter;
}
