import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'glass.dart';

class DirectionalIcon extends StatelessWidget {
  const DirectionalIcon(this.icon, {super.key, this.size, this.color});

  final IconData icon;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final glyph = Icon(icon, size: size, color: color);
    return rtl ? Transform.flip(flipX: true, child: glyph) : glyph;
  }
}

class KzBackButton extends StatelessWidget {
  const KzBackButton({super.key, this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => GlassCircleButton(
    semanticLabel: 'بازگشت',
    icon: const DirectionalIcon(FLucideIcons.arrowLeft, size: 20),
    onPressed: onPressed ?? () => context.canPop() ? context.pop() : context.go('/home'),
  );
}

class KzHeader extends StatelessWidget {
  const KzHeader({super.key, required this.title, this.actions = const [], this.showBack = true, this.onBack});

  final String title;
  final List<Widget> actions;
  final bool showBack;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          if (showBack) ...[KzBackButton(onPressed: onBack), const SizedBox(width: 12)],
          Expanded(
            child: Text(title, style: KzText.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          for (final action in actions) ...[const SizedBox(width: 8), action],
        ],
      ),
    );
  }
}

class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key, required this.leading, required this.trailing});

  final Widget leading;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(
        children: [
          leading,
          Expanded(
            child: Text('KILLZONE', textAlign: TextAlign.center, textDirection: TextDirection.ltr, style: KzText.brand),
          ),
          trailing,
        ],
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(
    this.title, {
    super.key,
    this.dotColor,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(16, 20, 16, 10),
  });

  final String title;
  final Color? dotColor;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          if (dotColor != null) ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(child: Text(title, style: KzText.section)),
          ?trailing,
        ],
      ),
    );
  }
}
