import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

enum KzButtonVariant { primary, success, glass, danger }

enum KzButtonSize { large, small }

class KzButton extends StatelessWidget {
  const KzButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = KzButtonVariant.primary,
    this.size = KzButtonSize.large,
    this.icon,
    this.loading = false,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final KzButtonVariant variant;
  final KzButtonSize size;
  final IconData? icon;
  final bool loading;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    final height = size == KzButtonSize.large ? 50.0 : 34.0;
    final gradient = switch (variant) {
      KzButtonVariant.primary => KzColors.blueGradient,
      KzButtonVariant.success => KzColors.greenGradient,
      KzButtonVariant.glass => KzColors.glassButtonGradient,
      KzButtonVariant.danger => KzColors.redGradient,
    };
    final glow = switch (variant) {
      KzButtonVariant.primary => const Color(0x520E58FA),
      KzButtonVariant.success => const Color(0x4416B46B),
      _ => const Color(0x00000000),
    };
    final foreground = variant == KzButtonVariant.danger ? KzColors.redLight : Colors.white;
    final textStyle = (size == KzButtonSize.large ? KzText.button : KzText.buttonSmall).copyWith(color: foreground);
    final child = loading
        ? SizedBox.square(
            dimension: size == KzButtonSize.large ? 22 : 16,
            child: const FCircularProgress(size: FCircularProgressSizeVariant.sm),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(label, style: textStyle, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              if (icon != null) ...[
                const SizedBox(width: 8),
                Icon(icon, size: size == KzButtonSize.large ? 20 : 15, color: foreground),
              ],
            ],
          );
    final body = AnimatedOpacity(
      duration: const Duration(milliseconds: 150),
      opacity: enabled || loading ? 1 : 0.45,
      child: Container(
        height: height,
        width: expand ? double.infinity : null,
        padding: EdgeInsets.symmetric(horizontal: size == KzButtonSize.large ? 22 : 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(KzRadius.pill),
          border: Border.all(
            color: variant == KzButtonVariant.danger ? const Color(0x55FF6B70) : const Color(0x33FFFFFF),
            width: 0.9,
          ),
          boxShadow: [
            BoxShadow(color: glow, blurRadius: 14, offset: const Offset(0, 4)),
            const BoxShadow(color: Color(0x44000000), blurRadius: 3, offset: Offset(0, 2)),
          ],
        ),
        child: child,
      ),
    );
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: enabled ? onPressed : null, child: body),
    );
  }
}

class KzTextLink extends StatelessWidget {
  const KzTextLink({super.key, required this.label, required this.onPressed, this.color = KzColors.link});

  final String label;
  final VoidCallback? onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onPressed,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Text(
          label,
          style: KzText.label.copyWith(
            color: onPressed == null ? KzColors.textFaint : color,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ),
  );
}
