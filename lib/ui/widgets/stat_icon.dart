import 'package:material_ui/material_ui.dart';

import '../icons.dart';
import '../theme.dart';

/// The stats a player profile shows, each with its own icon chip.
enum KzStat { score, game, rank }

/// A small glossy chip for a profile stat: a coloured gradient tile with a
/// white glyph, a top sheen and a soft glow in the stat's colour.
class KzStatIcon extends StatelessWidget {
  const KzStatIcon(this.stat, {super.key, this.size = 30});

  final KzStat stat;
  final double size;

  static IconData glyphFor(KzStat stat) => switch (stat) {
    KzStat.score => KzIcons.score,
    KzStat.game => KzIcons.game,
    KzStat.rank => KzIcons.rank,
  };

  static List<Color> colorsFor(KzStat stat) => switch (stat) {
    KzStat.score => const [Color(0xFFFFE07A), Color(0xFFFFB020), Color(0xFFD97A00)],
    KzStat.game => const [Color(0xFF7FB0FF), KzColors.blueSky, KzColors.blueDeep],
    KzStat.rank => const [Color(0xFFC6B4FF), Color(0xFF8B6BFF), Color(0xFF5A35D6)],
  };

  @override
  Widget build(BuildContext context) {
    final colors = colorsFor(stat);
    final radius = BorderRadius.circular(size * 0.3);
    return ExcludeSemantics(
      child: Container(
        key: ValueKey('stat-icon-${stat.name}'),
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
            stops: const [0, 0.5, 1],
          ),
          border: Border.all(color: const Color(0x59FFFFFF), width: 0.8),
          boxShadow: [
            BoxShadow(color: colors[1].withValues(alpha: 0.45), blurRadius: size * 0.4, spreadRadius: -size * 0.06),
          ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Glass sheen across the top half.
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: size * 0.5,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x47FFFFFF), Color(0x00FFFFFF)],
                    ),
                  ),
                ),
              ),
              Icon(
                glyphFor(stat),
                size: size * 0.54,
                color: Colors.white,
                shadows: [Shadow(color: colors[2].withValues(alpha: 0.8), blurRadius: size * 0.12)],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
