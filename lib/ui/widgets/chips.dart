import 'package:material_ui/material_ui.dart';

import '../theme.dart';

class SegmentedTabs extends StatelessWidget {
  const SegmentedTabs({super.key, required this.labels, required this.selected, required this.onChanged});

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        gradient: KzColors.glassGradient,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: KzColors.edge, width: 0.75),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Semantics(
                selected: i == selected,
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: i == selected ? KzColors.blueGradient : null,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: i == selected
                          ? const [BoxShadow(color: Color(0x520E58FA), blurRadius: 12, offset: Offset(0, 3))]
                          : null,
                    ),
                    child: Text(
                      labels[i],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: KzText.body.copyWith(
                        fontWeight: FontWeight.w700,
                        color: i == selected ? Colors.white : KzColors.textMuted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class KzChoiceChip extends StatelessWidget {
  const KzChoiceChip({super.key, required this.label, required this.selected, required this.onTap, this.leading});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Optional small widget before the label, such as a tier badge.
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 36,
          padding: EdgeInsetsDirectional.only(start: leading == null ? 16 : 8, end: 16),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: selected ? KzColors.blueGradient : KzColors.glassButtonGradient,
            borderRadius: BorderRadius.circular(KzRadius.chip),
            border: Border.all(color: selected ? const Color(0x33FFFFFF) : KzColors.edge, width: 0.75),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 6)],
              Text(
                label,
                style: KzText.small.copyWith(
                  color: selected ? Colors.white : KzColors.text,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ChipBar<T> extends StatelessWidget {
  const ChipBar({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
    this.leading,
  });

  final List<(T, String)> options;

  /// Optional leading widget per option value.
  final Widget? Function(T value)? leading;
  final T selected;
  final ValueChanged<T> onChanged;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        padding: padding,
        scrollDirection: Axis.horizontal,
        itemCount: options.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) => Center(
          child: KzChoiceChip(
            label: options[i].$2,
            selected: options[i].$1 == selected,
            leading: leading?.call(options[i].$1),
            onTap: () => onChanged(options[i].$1),
          ),
        ),
      ),
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: const Color(0xB3101012),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: KzColors.edge, width: 0.75),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: KzText.caption.copyWith(color: KzColors.text, fontWeight: FontWeight.w500, height: 1.2),
          ),
        ],
      ),
    );
  }
}

class CapacityBar extends StatelessWidget {
  const CapacityBar({super.key, required this.value, this.height = 5});

  final double value;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            const Positioned.fill(child: ColoredBox(color: Color(0x1FFFFFFF))),
            FractionallySizedBox(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: value.clamp(0, 1),
              child: const DecoratedBox(decoration: BoxDecoration(gradient: KzColors.progressGradient)),
            ),
          ],
        ),
      ),
    );
  }
}
