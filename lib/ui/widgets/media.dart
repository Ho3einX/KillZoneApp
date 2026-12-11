import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config.dart';
import '../theme.dart';
import '../icons.dart';

abstract final class AvatarArt {
  static const _art = [
    'assets/images/avatars/avatar_skull.webp',
    'assets/images/avatars/avatar_mask.webp',
    'assets/images/avatars/avatar_clown.webp',
    'assets/images/avatars/avatar_agent.webp',
  ];

  static String assetFor(String key) => tryAssetFor(key) ?? _art.first;

  /// The bundled art for an approved avatar key such as `avatar_03`, or null
  /// when the key is empty or carries no avatar number.
  static String? tryAssetFor(String? key) {
    final number = int.tryParse((key ?? '').replaceAll(RegExp(r'[^0-9]'), ''));
    if (number == null || number < 1) return null;
    return _art[(number - 1) % _art.length];
  }
}

/// A player's avatar for rankings: the bundled art for the approved avatar key,
/// or the player's initials when the key is missing or unknown.
class PlayerAvatar extends StatelessWidget {
  const PlayerAvatar({
    super.key,
    required this.avatarKey,
    required this.name,
    this.size = 40,
    this.ring,
    this.ringWidth = 2,
    this.glow,
  });

  final String? avatarKey;
  final String name;
  final double size;
  final Gradient? ring;
  final double ringWidth;
  final Color? glow;

  static String initials(String name) {
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return '؟';
    String first(String w) => String.fromCharCode(w.runes.first).toUpperCase();
    if (words.length == 1) return first(words.first);
    // A zero-width non-joiner keeps two Persian initials from joining into a word.
    return '${first(words[0])}\u200c${first(words[1])}';
  }

  @override
  Widget build(BuildContext context) {
    final asset = AvatarArt.tryAssetFor(avatarKey);
    final fallback = Container(
      key: const ValueKey('avatar-initials'),
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF274A8F), Color(0xFF101C3A)],
        ),
      ),
      child: Text(
        initials(name),
        textDirection: TextDirection.rtl,
        style: KzText.bodyStrong.copyWith(fontSize: size * 0.36, height: 1.1, fontWeight: FontWeight.w800),
      ),
    );
    final face = ClipOval(
      child: SizedBox.square(
        dimension: size,
        child: asset == null
            ? fallback
            : Image.asset(
                asset,
                fit: BoxFit.cover,
                cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
                semanticLabel: 'آواتار $name',
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
    return Container(
      padding: EdgeInsets.all(ringWidth),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: ring ?? const LinearGradient(colors: [Color(0x59FFFFFF), Color(0x26FFFFFF)]),
        boxShadow: glow == null ? null : [BoxShadow(color: glow!, blurRadius: size * 0.35, spreadRadius: -2)],
      ),
      child: Container(
        padding: const EdgeInsets.all(1.5),
        decoration: const BoxDecoration(shape: BoxShape.circle, color: KzColors.background),
        child: face,
      ),
    );
  }
}

/// A bare avatar for rooms (lobby seats, participant and invitation lists):
/// the avatar art clipped to a circle, or to a rounded square when [radius]
/// is set, with the player's initials when the key is missing or unknown. It
/// never draws a frame, border or ring.
class BareAvatar extends StatelessWidget {
  const BareAvatar({super.key, required this.avatarKey, required this.name, this.size = 40, this.radius});

  final String? avatarKey;
  final String name;
  final double size;

  /// Corner radius of a rounded-square clip; null clips to a circle.
  final double? radius;

  @override
  Widget build(BuildContext context) {
    final asset = AvatarArt.tryAssetFor(avatarKey);
    final fallback = Container(
      key: const ValueKey('bare-avatar-initials'),
      alignment: Alignment.center,
      color: const Color(0xFF1B2F5C),
      child: Text(
        PlayerAvatar.initials(name),
        textDirection: TextDirection.rtl,
        maxLines: 1,
        style: KzText.bodyStrong.copyWith(fontSize: size * 0.36, height: 1.1, fontWeight: FontWeight.w800),
      ),
    );
    final face = SizedBox.square(
      dimension: size,
      child: asset == null
          ? fallback
          : Image.asset(
              asset,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.medium,
              cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
              semanticLabel: 'آواتار $name',
              errorBuilder: (_, _, _) => fallback,
            ),
    );
    final r = radius;
    return r == null
        ? ClipOval(key: const ValueKey('bare-avatar'), child: face)
        : ClipRRect(key: const ValueKey('bare-avatar'), borderRadius: BorderRadius.circular(r), child: face);
  }
}

class KzAvatar extends StatelessWidget {
  const KzAvatar({super.key, required this.avatarKey, this.size = 40, this.ring = true, this.ringColor});

  final String avatarKey;
  final double size;
  final bool ring;
  final Color? ringColor;

  @override
  Widget build(BuildContext context) {
    final image = ClipOval(
      child: Image.asset(
        AvatarArt.assetFor(avatarKey),
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
        semanticLabel: 'آواتار',
      ),
    );
    if (!ring) return image;
    return Container(
      padding: const EdgeInsets.all(1.5),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: ringColor ?? const Color(0x59FFFFFF)),
      ),
      child: image,
    );
  }
}

class FramedAvatar extends StatelessWidget {
  const FramedAvatar({super.key, required this.avatarKey, this.size = 112});

  final String avatarKey;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Padding(
            padding: EdgeInsets.all(size * 0.17),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(size * 0.06),
              child: Image.asset(AvatarArt.assetFor(avatarKey), fit: BoxFit.cover),
            ),
          ),
          Image.asset('assets/images/avatars/frame.webp', width: size, height: size, fit: BoxFit.contain),
        ],
      ),
    );
  }
}

abstract final class RoomArt {
  static const _br = [
    'assets/images/banners/br_gold.webp',
    'assets/images/banners/br_purple.webp',
    'assets/images/banners/br_blue.webp',
  ];
  static const _mp = [
    'assets/images/banners/mp_grey.webp',
    'assets/images/banners/mp_desert.webp',
    'assets/images/banners/mp_skull.webp',
  ];

  static String assetFor({required String gameType, required String teamFormat}) {
    final list = gameType == 'multiplayer' ? _mp : _br;
    final index = switch (teamFormat) {
      'duo' => 1,
      'squad' => 2,
      _ => 0,
    };
    return list[index];
  }
}

class ServerImage extends StatelessWidget {
  const ServerImage({
    super.key,
    required this.fileId,
    this.fallbackAsset,
    this.fallback,
    this.fit = BoxFit.cover,
    this.headers,
  }) : assert(fallbackAsset != null || fallback != null);

  final String? fileId;
  final String? fallbackAsset;

  /// Shown instead of [fallbackAsset] while loading, on error and offline.
  final Widget? fallback;
  final BoxFit fit;
  final Map<String, String>? headers;

  @override
  Widget build(BuildContext context) {
    final fallback =
        this.fallback ?? Image.asset(fallbackAsset!, fit: fit, width: double.infinity, height: double.infinity);
    final id = fileId;
    if (id == null || id.isEmpty || !AppConfig.isConfigured) return fallback;
    return CachedNetworkImage(
      imageUrl: AppConfig.fileUrl(id),
      httpHeaders: headers,
      fit: fit,
      width: double.infinity,
      height: double.infinity,
      fadeInDuration: const Duration(milliseconds: 180),
      placeholder: (_, _) => fallback,
      errorWidget: (_, _, _) => fallback,
    );
  }
}

/// The in-memory image of a private file (receipt, ticket attachment), sent
/// with the user's token; null when it cannot be loaded here.
///
/// Private attachments are kept in memory only: unlike CachedNetworkImage
/// they are never written to the on-disk cache in plaintext. [NetworkImage]
/// lives in the in-memory [ImageCache] only.
ImageProvider? privateFileImageProvider(String fileId, String? token) {
  if (!AppConfig.isConfigured || token == null) return null;
  return NetworkImage(AppConfig.fileUrl(fileId), headers: {'Authorization': 'Bearer $token'});
}

class PrivateFileImage extends StatelessWidget {
  const PrivateFileImage({super.key, required this.fileId, required this.token, this.size = 72, this.radius = 12});

  final String fileId;
  final String? token;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: size,
      height: size,
      color: const Color(0x14FFFFFF),
      alignment: Alignment.center,
      child: Icon(KzIcons.image, color: KzColors.textMuted, size: size < 40 ? size * 0.6 : 24),
    );
    final image = privateFileImageProvider(fileId, token);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: image == null
          ? placeholder
          : Image(
              image: image,
              width: size,
              height: size,
              fit: BoxFit.cover,
              frameBuilder: (_, child, frame, wasSync) => wasSync || frame != null ? child : placeholder,
              errorBuilder: (_, _, _) => placeholder,
            ),
    );
  }
}

class KzLogo extends StatelessWidget {
  const KzLogo({super.key, this.size = 96, this.glow = true});

  static const asset = 'assets/images/logo/logo.webp';

  final double size;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      asset,
      width: size,
      height: size,
      filterQuality: FilterQuality.high,
      semanticLabel: 'KILLZONE',
    );
    if (!glow) return image;
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: const Color(0x550E58FA), blurRadius: size * 0.45, spreadRadius: -size * 0.12)],
        ),
        child: image,
      ),
    );
  }
}
