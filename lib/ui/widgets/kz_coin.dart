import 'package:material_ui/material_ui.dart';

/// The KILLZONE gold coin used next to Toman amounts.
///
/// Plays the looping animated WebP (a 3D spin, a shine sweep and two sparkle
/// twinkles, 2 s at 24 fps). When the platform asks to reduce motion
/// ([MediaQuery.disableAnimationsOf]) or [animate] is false, the still PNG
/// (the coin face-on) is shown instead.
class KzCoin extends StatelessWidget {
  const KzCoin({super.key, this.size = 20, this.animate = true});

  static const animatedAsset = 'assets/images/coin/coin.webp';
  static const stillAsset = 'assets/images/coin/coin.png';

  /// Keys of the two states, for tests.
  static const animatedKey = ValueKey('kz-coin-animated');
  static const stillKey = ValueKey('kz-coin-still');

  /// Square box the coin art is drawn in; the coin itself fills ~80% of it.
  final double size;
  final bool animate;

  /// Whether the coin may animate here.
  static bool motionAllowed(BuildContext context) => !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);

  @override
  Widget build(BuildContext context) {
    final moving = animate && motionAllowed(context);
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2;
    final decode = (size * dpr).round();
    return Image.asset(
      moving ? animatedAsset : stillAsset,
      key: moving ? animatedKey : stillKey,
      width: size,
      height: size,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      // The art is 112 px; only ever shrink the decode.
      cacheWidth: decode < 112 ? decode : null,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => SizedBox.square(dimension: size),
    );
  }
}
