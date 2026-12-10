import 'package:material_ui/material_ui.dart';

import '../../data/models/ranking.dart';
import '../icons.dart';
import '../theme.dart';
import 'media.dart';

/// The bundled badge art, one per default tier of the backend seed.
enum RankArt { wood, bronze, silver, gold, legendary }

/// Maps a [RankTier] to its bundled badge art and asset paths.
///
/// Tiers are dynamic (the Owner can rename or add them), so a tier is matched
/// by its `order` first (1–5 are the seeded جام چوبی → افسانه), then by its
/// name, and anything else gets the generic badge (`null`).
abstract final class RankBadgeAssets {
  static const dir = 'assets/images/ranks';

  static const byOrder = <int, RankArt>{
    1: RankArt.wood,
    2: RankArt.bronze,
    3: RankArt.silver,
    4: RankArt.gold,
    5: RankArt.legendary,
  };

  // Keys are normalised with [normalizeName].
  static const _byName = <String, RankArt>{
    'جامچوبی': RankArt.wood,
    'چوبی': RankArt.wood,
    'چوب': RankArt.wood,
    'wood': RankArt.wood,
    'wooden': RankArt.wood,
    'برنز': RankArt.bronze,
    'برنزی': RankArt.bronze,
    'bronze': RankArt.bronze,
    'نقره': RankArt.silver,
    'نقرهای': RankArt.silver,
    'silver': RankArt.silver,
    'طلا': RankArt.gold,
    'طلایی': RankArt.gold,
    'gold': RankArt.gold,
    'افسانه': RankArt.legendary,
    'افسانهای': RankArt.legendary,
    'legendary': RankArt.legendary,
    'legend': RankArt.legendary,
  };

  // Substring fallback for names such as «جام طلایی فصل ۳», strongest first.
  static const _contains = <(String, RankArt)>[
    ('افسانه', RankArt.legendary),
    ('legend', RankArt.legendary),
    ('طلا', RankArt.gold),
    ('gold', RankArt.gold),
    ('نقره', RankArt.silver),
    ('silver', RankArt.silver),
    ('برنز', RankArt.bronze),
    ('bronze', RankArt.bronze),
    ('چوب', RankArt.wood),
    ('wood', RankArt.wood),
  ];

  static String normalizeName(String name) => name
      .trim()
      .toLowerCase()
      .replaceAll('ي', 'ی')
      .replaceAll('ى', 'ی')
      .replaceAll('ك', 'ک')
      .replaceAll(RegExp('[\\s\u200c\u200d\u200e\u200f_\\-ـ]'), '');

  /// Art for [tier]: by `order` 1–5, else by name, else null (generic badge).
  static RankArt? artFor(RankTier tier) => byOrder[tier.order] ?? artForName(tier.name);

  /// Art for a bare tier name (e.g. a leaderboard row's `rank_name`).
  static RankArt? artForName(String? name) {
    if (name == null) return null;
    final key = normalizeName(name);
    if (key.isEmpty) return null;
    final exact = _byName[key];
    if (exact != null) return exact;
    for (final (needle, art) in _contains) {
      if (key.contains(needle)) return art;
    }
    return null;
  }

  static String animated(RankArt art) => '$dir/${art.name}.webp';
  static String still(RankArt art) => '$dir/${art.name}.png';
  static String locked(RankArt art) => '$dir/${art.name}_locked.png';
  static String lockedAnimated(RankArt art) => '$dir/${art.name}_locked.webp';

  /// The asset a badge shows for [art] in the given state.
  static String assetFor(RankArt art, {bool locked = false, bool animated = true}) {
    if (locked) return animated ? lockedAnimated(art) : RankBadgeAssets.locked(art);
    return animated ? RankBadgeAssets.animated(art) : still(art);
  }

  /// Every bundled badge asset, for precaching and asset checks.
  static List<String> get all => [
    for (final art in RankArt.values) ...[animated(art), still(art), locked(art), lockedAnimated(art)],
  ];

  /// The glow colour behind an unlocked badge.
  static Color accentFor(RankArt? art) => switch (art) {
    RankArt.wood => const Color(0xFFE0A15A),
    RankArt.bronze => const Color(0xFFF08A4B),
    RankArt.silver => const Color(0xFFBFD4FF),
    RankArt.gold => KzColors.gold,
    RankArt.legendary => const Color(0xFF8B6BFF),
    null => KzColors.blueLight,
  };
}

/// A tier's badge: animated art for unlocked tiers, the padlocked grey art for
/// locked ones, the Owner's uploaded icon when the tier has `icon_file_id`,
/// and a generic shield for tiers that match no bundled art.
///
/// When the platform asks to reduce motion ([MediaQuery.disableAnimationsOf])
/// or [animate] is false the still PNG is shown instead of the animation.
class RankBadge extends StatelessWidget {
  const RankBadge(
    this.tier, {
    super.key,
    this.locked = false,
    this.size = 64,
    this.animate = true,
    this.glow = false,
    this.name,
  });

  /// A badge for a tier known only by name, such as a row's `rank_name`.
  const RankBadge.named(String this.name, {super.key, this.locked = false, this.size = 20, this.animate = false})
    : tier = null,
      glow = false;

  final RankTier? tier;
  final String? name;
  final bool locked;
  final double size;
  final bool animate;

  /// Soft coloured halo behind the badge, used for the current tier.
  final bool glow;

  /// Whether animated badges may play here.
  static bool motionAllowed(BuildContext context) => !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);

  RankArt? get art => tier != null ? RankBadgeAssets.artFor(tier!) : RankBadgeAssets.artForName(name);

  @override
  Widget build(BuildContext context) {
    final art = this.art;
    final label = tier?.name ?? name ?? '';
    final moving = animate && motionAllowed(context);
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2;
    final decodeWidth = (size * dpr).round();
    Widget image;
    if (art == null) {
      image = GenericRankBadge(size: size, locked: locked);
      final iconId = tier?.iconFileId;
      if (!locked && iconId != null && iconId.isNotEmpty) {
        image = ServerImage(fileId: iconId, fallback: image, fit: BoxFit.contain);
      }
    } else {
      final asset = RankBadgeAssets.assetFor(art, locked: locked, animated: moving);
      image = Image.asset(
        asset,
        key: ValueKey(asset),
        width: size,
        height: size,
        fit: BoxFit.contain,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
        // Only shrink the decode; the art is 256 px.
        cacheWidth: decodeWidth < 256 ? decodeWidth : null,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => GenericRankBadge(size: size, locked: locked),
      );
      final iconId = tier?.iconFileId;
      if (!locked && iconId != null && iconId.isNotEmpty) {
        image = ServerImage(fileId: iconId, fallbackAsset: asset, fallback: image, fit: BoxFit.contain);
      }
    }
    Widget badge = SizedBox.square(dimension: size, child: image);
    if (glow && !locked) {
      final accent = RankBadgeAssets.accentFor(art);
      badge = DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [accent.withValues(alpha: 0.42), accent.withValues(alpha: 0.12), accent.withValues(alpha: 0)],
            stops: const [0, 0.45, 0.72],
          ),
        ),
        child: badge,
      );
    }
    return Semantics(image: true, label: locked ? 'نشان قفل‌شدهٔ $label' : 'نشان رتبهٔ $label', child: badge);
  }
}

/// Fallback badge for a tier with no bundled art.
class GenericRankBadge extends StatelessWidget {
  const GenericRankBadge({super.key, required this.size, this.locked = false});

  final double size;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final inner = size * 0.7;
    return Center(
      key: ValueKey(locked ? 'rank-badge-generic-locked' : 'rank-badge-generic'),
      child: Container(
        width: inner,
        height: inner,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: locked
              ? const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF4A4C55), Color(0xFF24252B)],
                )
              : KzColors.blueGradient,
          border: Border.all(color: const Color(0x40FFFFFF), width: size * 0.025),
          boxShadow: locked
              ? null
              : [
                  BoxShadow(
                    color: KzColors.blueLight.withValues(alpha: 0.45),
                    blurRadius: size * 0.2,
                    spreadRadius: -2,
                  ),
                ],
        ),
        child: Icon(
          locked ? KzIcons.lock : KzIcons.trophy,
          size: inner * 0.5,
          color: locked ? const Color(0xFFB9BCC8) : Colors.white,
        ),
      ),
    );
  }
}
