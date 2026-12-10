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

  static String assetFor(String key) {
    final number = int.tryParse(key.replaceAll(RegExp(r'[^0-9]'), ''));
    if (number == null || number < 1) return _art.first;
    return _art[(number - 1) % _art.length];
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
    required this.fallbackAsset,
    this.fit = BoxFit.cover,
    this.headers,
  });

  final String? fileId;
  final String fallbackAsset;
  final BoxFit fit;
  final Map<String, String>? headers;

  @override
  Widget build(BuildContext context) {
    final fallback = Image.asset(fallbackAsset, fit: fit, width: double.infinity, height: double.infinity);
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

class PrivateFileImage extends StatelessWidget {
  const PrivateFileImage({super.key, required this.fileId, required this.token, this.size = 72});

  final String fileId;
  final String? token;
  final double size;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: size,
      height: size,
      color: const Color(0x14FFFFFF),
      alignment: Alignment.center,
      child: const Icon(KzIcons.image, color: KzColors.textMuted),
    );
    if (!AppConfig.isConfigured || token == null) return placeholder;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      // Private attachments (receipts, ticket files) are kept in memory only:
      // unlike CachedNetworkImage they are never written to the on-disk cache
      // in plaintext.
      child: Image.network(
        AppConfig.fileUrl(fileId),
        headers: {'Authorization': 'Bearer $token'},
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
