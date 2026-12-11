import '../../core/network/json.dart';

/// A rank tier as the frames API names it: its position (1 = lowest).
class FrameTier {
  const FrameTier({required this.order, this.name, this.minScore});

  factory FrameTier.fromJson(JsonMap json) => FrameTier(
    order: asInt(json['order']),
    name: asStringOrNull(json['name']),
    minScore: asIntOrNull(json['min_score']),
  );

  final int order;
  final String? name;
  final int? minScore;
}

class AvatarFrameItem {
  const AvatarFrameItem({
    required this.key,
    required this.name,
    required this.animated,
    required this.unlocked,
    required this.unlockTier,
  });

  factory AvatarFrameItem.fromJson(JsonMap json) => AvatarFrameItem(
    key: asString(json['key']),
    name: asString(json['name']),
    animated: asBool(json['animated']),
    unlocked: asBool(json['unlocked']),
    unlockTier: FrameTier.fromJson(asMap(json['unlock_tier'])),
  );

  final String key;
  final String name;
  final bool animated;
  final bool unlocked;
  final FrameTier unlockTier;
}

/// `GET /me/frames` and `PUT /me/frame`.
class AvatarFrames {
  const AvatarFrames({
    required this.choice,
    required this.current,
    required this.tier,
    required this.unlockedCount,
    required this.items,
  });

  factory AvatarFrames.fromJson(JsonMap json) => AvatarFrames(
    choice: asString(json['choice'], auto),
    current: asStringOrNull(json['current']),
    tier: asMapOrNull(json['tier']) == null ? null : FrameTier.fromJson(asMap(json['tier'])),
    unlockedCount: asInt(json['unlocked_count']),
    items: mapList(json['items'], AvatarFrameItem.fromJson),
  );

  static const auto = 'auto';
  static const none = 'none';

  /// `auto`, `none` or a frame key.
  final String choice;

  /// The frame everyone sees (null = no frame).
  final String? current;
  final FrameTier? tier;
  final int unlockedCount;
  final List<AvatarFrameItem> items;
}
