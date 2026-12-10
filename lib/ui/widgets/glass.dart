import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

enum GlassTint { none, blue, gold, red, green }

class KzBackdrop extends StatelessWidget {
  const KzBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: KzColors.background,
        image: DecorationImage(
          image: AssetImage('assets/images/background/pattern.webp'),
          fit: BoxFit.cover,
          alignment: Alignment.topCenter,
        ),
      ),
      child: child,
    );
  }
}

class KzScaffold extends StatelessWidget {
  const KzScaffold({super.key, required this.body, this.bottom, this.resizeToAvoidBottomInset = true});

  final Widget body;
  final Widget? bottom;
  final bool resizeToAvoidBottomInset;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: KzBackdrop(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          resizeToAvoidBottomInset: resizeToAvoidBottomInset,
          body: SafeArea(bottom: bottom == null, child: body),
          bottomNavigationBar: bottom,
        ),
      ),
    );
  }
}

class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = KzRadius.card,
    this.tint = GlassTint.none,
    this.strong = false,
    this.borderColor,
    this.bordered = true,
    this.onTap,
    this.margin,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final GlassTint tint;
  final bool strong;
  final Color? borderColor;

  /// Whether the hairline outline is drawn; the glass fill, radius and
  /// shadow stay either way.
  final bool bordered;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    final tintGradient = switch (tint) {
      GlassTint.none => null,
      GlassTint.blue => const RadialGradient(
        center: Alignment.topRight,
        radius: 1.1,
        colors: [Color(0x610049D6), Color(0x000049D6)],
      ),
      GlassTint.gold => const RadialGradient(
        center: Alignment.topRight,
        radius: 1.1,
        colors: [Color(0x38FFC53D), Color(0x00FFC53D)],
      ),
      GlassTint.red => const RadialGradient(
        center: Alignment.bottomCenter,
        radius: 1,
        colors: [Color(0x598E2A3A), Color(0x148E2A3A)],
      ),
      GlassTint.green => const RadialGradient(
        center: Alignment.topRight,
        radius: 1.1,
        colors: [Color(0x3816B46B), Color(0x0016B46B)],
      ),
    };
    Widget content = Padding(padding: padding, child: child);
    if (tintGradient != null) {
      content = DecoratedBox(
        decoration: BoxDecoration(gradient: tintGradient, borderRadius: shape),
        child: content,
      );
    }
    final card = Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: shape,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: strong
              ? const [KzColors.glassStrongTop, KzColors.glassStrongBottom]
              : const [KzColors.glassTop, KzColors.glassBottom],
        ),
        border: bordered ? Border.all(color: borderColor ?? KzColors.edge, width: 0.75) : null,
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 18, offset: Offset(0, 8))],
      ),
      child: ClipRRect(borderRadius: shape, child: content),
    );
    if (onTap == null) return card;
    return Semantics(
      button: true,
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: card),
    );
  }
}

class GlassCircleButton extends StatelessWidget {
  const GlassCircleButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.size = 44,
    this.semanticLabel,
    this.badge,
  });

  final Widget icon;
  final VoidCallback? onPressed;
  final double size;
  final String? semanticLabel;
  final int? badge;

  @override
  Widget build(BuildContext context) {
    final button = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: KzColors.glassGradient,
        border: Border.all(color: KzColors.edge, width: 0.75),
        boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 14, offset: Offset(0, 6))],
      ),
      alignment: Alignment.center,
      child: IconTheme(
        data: const IconThemeData(color: KzColors.text, size: 20),
        child: icon,
      ),
    );
    return Semantics(
      button: true,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            button,
            if (badge != null && badge! > 0) PositionedDirectional(top: -4, end: -4, child: CountBadge(count: badge!)),
          ],
        ),
      ),
    );
  }
}

class CountBadge extends StatelessWidget {
  const CountBadge({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final text = count > 99 ? '+۹۹' : _fa(count);
    return Container(
      constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: KzColors.badge,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: KzColors.background, width: 1.5),
      ),
      alignment: Alignment.center,
      child: Text(
        text,
        style: KzText.caption.copyWith(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 10, height: 1.2),
      ),
    );
  }

  static String _fa(int n) {
    const digits = '۰۱۲۳۴۵۶۷۸۹';
    return n.toString().split('').map((c) => digits[int.parse(c)]).join();
  }
}

class GlassDivider extends StatelessWidget {
  const GlassDivider({super.key, this.indent = 0});

  final double indent;

  @override
  Widget build(BuildContext context) => Container(
    height: 0.75,
    margin: EdgeInsetsDirectional.only(start: indent),
    color: KzColors.edgeSoft,
  );
}
