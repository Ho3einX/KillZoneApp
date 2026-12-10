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

/// A Toman amount laid out like the home bar: «amount · coin · تومان»
/// (read right to left).
///
/// [amount] is the already formatted number (Persian digits, sign if any).
/// The coin is still by default; animate only a single prominent coin on a
/// screen, never one per row of a long list.
class KzTomanAmount extends StatelessWidget {
  const KzTomanAmount(
    this.amount, {
    super.key,
    required this.style,
    this.coinSize = 16,
    this.animate = false,
    this.unitStyle,
    this.gap = 3,
    this.coinKey,
  });

  final String amount;
  final TextStyle style;
  final double coinSize;
  final bool animate;

  /// Style of «تومان»; defaults to [style] at 80% size, regular weight.
  final TextStyle? unitStyle;
  final double gap;
  final Key? coinKey;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$amount تومان',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(amount, style: style, maxLines: 1, textDirection: TextDirection.rtl),
          SizedBox(width: gap),
          KzCoin(key: coinKey, size: coinSize, animate: animate),
          SizedBox(width: gap),
          Text(
            'تومان',
            maxLines: 1,
            style: unitStyle ?? style.copyWith(fontSize: (style.fontSize ?? 14) * 0.8, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}
