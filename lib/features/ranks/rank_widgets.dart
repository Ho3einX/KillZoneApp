import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/persian.dart';
import '../../data/models/ranking.dart';
import '../../ui/icons.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/header.dart';
import '../../ui/widgets/rank_badge.dart';
import '../../ui/widgets/states.dart';
import '../profile/profile_providers.dart';
import 'rank_ladder.dart';

const rankLadderRoute = '/ranks';

String tierRangeLabel(RankTier tier) => tier.maxScore == null
    ? 'از ${Fa.number(tier.minScore)} امتیاز به بالا'
    : '${Fa.number(tier.minScore)} تا ${Fa.number(tier.maxScore!)} امتیاز';

String pointsToUnlockLabel(int points) => '${Fa.number(points)} امتیاز تا باز شدن';

/// «رتبه فعلی شما» pill.
class CurrentRankTag extends StatelessWidget {
  const CurrentRankTag({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('current-rank-tag'),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
      decoration: BoxDecoration(
        gradient: KzColors.blueGradient,
        borderRadius: BorderRadius.circular(KzRadius.pill),
        boxShadow: const [BoxShadow(color: Color(0x520E58FA), blurRadius: 10, offset: Offset(0, 2))],
      ),
      child: Text(
        'رتبه فعلی شما',
        maxLines: 1,
        style: KzText.caption.copyWith(color: Colors.white, fontWeight: FontWeight.w800, height: 1.5),
      ),
    );
  }
}

/// A rounded progress bar that fills from the start side (right in RTL).
class RankProgressBar extends StatelessWidget {
  const RankProgressBar({super.key, required this.value, this.height = 6});

  final double value;
  final double height;

  @override
  Widget build(BuildContext context) {
    final fraction = value.clamp(0.0, 1.0);
    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, constraints) => Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(color: const Color(0x1FFFFFFF), borderRadius: BorderRadius.circular(height)),
              ),
            ),
            PositionedDirectional(
              start: 0,
              top: 0,
              bottom: 0,
              width: constraints.maxWidth * fraction,
              child: DecoratedBox(
                key: const ValueKey('rank-progress-fill'),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(height),
                  gradient: const LinearGradient(colors: [KzColors.blueSky, KzColors.blue]),
                  boxShadow: fraction == 0
                      ? null
                      : [BoxShadow(color: KzColors.blueLight.withValues(alpha: 0.5), blurRadius: height * 1.4)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Progress toward the next tier, from `points_to_next_tier`.
class RankProgress extends StatelessWidget {
  const RankProgress({super.key, required this.ladder});

  final RankLadder ladder;

  @override
  Widget build(BuildContext context) {
    final next = ladder.next;
    final percent = (ladder.progress * 100).round();
    return Column(
      key: const ValueKey('rank-progress'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                ladder.atTop
                    ? 'به بالاترین رتبه رسیده‌اید'
                    : next == null
                    ? 'ردهٔ بعدی تعریف نشده است'
                    : '${Fa.number(ladder.pointsToNext ?? 0)} امتیاز تا ${next.name}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KzText.small.copyWith(color: KzColors.text, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '٪${Fa.digits(percent)}',
              style: KzText.small.copyWith(color: KzColors.link, fontWeight: FontWeight.w800),
            ),
          ],
        ),
        const SizedBox(height: 6),
        RankProgressBar(value: ladder.progress, height: 7),
      ],
    );
  }
}

/// The player's current badge, big, with name, score and progress.
class CurrentRankHero extends StatelessWidget {
  const CurrentRankHero({
    super.key,
    required this.ladder,
    this.onViewAll,
    this.badgeSize = 136,
    this.showStrip = false,
  });

  final RankLadder ladder;
  final VoidCallback? onViewAll;
  final double badgeSize;
  final bool showStrip;

  @override
  Widget build(BuildContext context) {
    final current = ladder.current;
    return GlassCard(
      key: const ValueKey('current-rank-hero'),
      radius: KzRadius.hero,
      strong: true,
      // No outline: the glass, the tier-coloured glow and the radius carry
      // the card on both the profile and the /ranks ladder.
      bordered: false,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: -16,
            right: -16,
            top: -14,
            bottom: -16,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0, -0.45),
                    radius: 0.9,
                    colors: [
                      RankBadgeAssets.accentFor(current == null ? null : RankBadgeAssets.artFor(current))
                          .withValues(alpha: 0.16),
                      const Color(0x00000000),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text('رتبهٔ من', style: KzText.section)),
                  if (onViewAll != null) _ViewAllLink(onTap: onViewAll!),
                ],
              ),
              const SizedBox(height: 4),
              Center(
                child: current == null
                    ? GenericRankBadge(size: badgeSize, locked: true)
                    : RankBadge(current, size: badgeSize, glow: true),
              ),
              const SizedBox(height: 4),
              Text(
                current?.name ?? 'هنوز رتبه‌ای ندارید',
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KzText.title.copyWith(fontSize: 22, fontWeight: FontWeight.w800, height: 1.3),
              ),
              if (current != null) ...[const SizedBox(height: 6), const Center(child: CurrentRankTag())],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _HeroStat(label: 'امتیاز شما', value: Fa.number(ladder.score), color: KzColors.gold),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _HeroStat(
                      label: 'جایگاه در رده',
                      value: ladder.positionInTier == null ? '—' : '#${Fa.digits(ladder.positionInTier!)}',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _HeroStat(
                      label: 'رتبه‌های باز',
                      value: '${Fa.digits(ladder.unlockedCount)} از ${Fa.digits(ladder.steps.length)}',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              RankProgress(ladder: ladder),
              if (showStrip && ladder.steps.length > 1) ...[const SizedBox(height: 16), RankStrip(ladder: ladder)],
            ],
          ),
        ],
      ),
    );
  }
}

class _ViewAllLink extends StatelessWidget {
  const _ViewAllLink({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        key: const ValueKey('rank-view-all'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'مشاهده همه رتبه‌ها',
                style: KzText.small.copyWith(color: KzColors.link, fontWeight: FontWeight.w700),
              ),
              const SizedBox(width: 2),
              const DirectionalIcon(KzIcons.chevronRight, size: 14, color: KzColors.link),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.label, required this.value, this.color = KzColors.text});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 54,
      decoration: BoxDecoration(
        color: const Color(0x14FFFFFF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: KzColors.edgeSoft),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(label, maxLines: 1, style: KzText.caption.copyWith(fontSize: 10)),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KzText.bodyStrong.copyWith(color: color, fontWeight: FontWeight.w800, height: 1.35),
          ),
        ],
      ),
    );
  }
}

/// Every tier in a row, lowest at the start (right in RTL); locked tiers grey.
class RankStrip extends StatelessWidget {
  const RankStrip({super.key, required this.ladder});

  final RankLadder ladder;

  @override
  Widget build(BuildContext context) {
    final ascending = ladder.steps.reversed.toList();
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
      decoration: BoxDecoration(
        color: const Color(0x0DFFFFFF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: KzColors.edgeSoft),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final step in ascending)
            Expanded(
              child: Column(
                key: ValueKey('rank-strip-${step.tier.id}'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  RankBadge(step.tier, size: step.isCurrent ? 48 : 40, locked: step.isLocked, animate: step.isCurrent),
                  const SizedBox(height: 4),
                  Text(
                    step.tier.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KzText.caption.copyWith(
                      fontSize: 10,
                      color: step.isCurrent ? KzColors.text : (step.isLocked ? KzColors.textFaint : KzColors.textMuted),
                      fontWeight: step.isCurrent ? FontWeight.w800 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// One tier on the full ladder.
class RankLadderTile extends StatelessWidget {
  const RankLadderTile({super.key, required this.step, required this.ladder});

  final RankStep step;
  final RankLadder ladder;

  @override
  Widget build(BuildContext context) {
    final tier = step.tier;
    final current = step.isCurrent;
    final locked = step.isLocked;
    final accent = RankBadgeAssets.accentFor(RankBadgeAssets.artFor(tier));
    return GlassCard(
      key: ValueKey('rank-tile-${tier.id}'),
      padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
      strong: current,
      borderColor: current ? const Color(0x994A86FF) : null,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (current)
            Positioned.directional(
              textDirection: Directionality.of(context),
              start: -12,
              end: -14,
              top: -12,
              bottom: -12,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: AlignmentDirectional.centerStart.resolve(Directionality.of(context)),
                      radius: 1.2,
                      colors: [accent.withValues(alpha: 0.20), const Color(0x00000000)],
                    ),
                  ),
                ),
              ),
            ),
          Row(
            children: [
              RankBadge(tier, size: current ? 84 : 72, locked: locked, glow: current, animate: !locked || step.isNext),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            tier.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: (current ? KzText.headline : KzText.bodyStrong).copyWith(
                              color: locked ? KzColors.textMuted : KzColors.text,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (current) ...[const SizedBox(width: 8), const CurrentRankTag()],
                      ],
                    ),
                    Text(
                      tierRangeLabel(tier),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: KzText.caption.copyWith(color: locked ? KzColors.textFaint : KzColors.textMuted),
                    ),
                    const SizedBox(height: 6),
                    if (current)
                      Text(
                        'امتیاز شما: ${Fa.number(ladder.score)}',
                        style: KzText.small.copyWith(color: KzColors.gold, fontWeight: FontWeight.w800),
                      )
                    else if (locked)
                      _StatusLine(
                        icon: KzIcons.lock,
                        color: step.isNext ? KzColors.link : KzColors.textMuted,
                        label: pointsToUnlockLabel(step.pointsToUnlock ?? 0),
                      )
                    else
                      const _StatusLine(icon: KzIcons.circleCheck, color: KzColors.greenLight, label: 'باز شده'),
                    if (step.isNext) ...[
                      const SizedBox(height: 7),
                      RankProgressBar(key: const ValueKey('next-tier-progress'), value: ladder.progress, height: 6),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.icon, required this.color, required this.label});

  final IconData icon;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KzText.small.copyWith(color: color, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

/// Every tier, highest first, as slivers.
class RankLadderList extends StatelessWidget {
  const RankLadderList({super.key, required this.ladder});

  final RankLadder ladder;

  @override
  Widget build(BuildContext context) {
    return SliverList.separated(
      itemCount: ladder.steps.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, i) => RankLadderTile(step: ladder.steps[i], ladder: ladder),
    );
  }
}

/// Shown where the rankings module is switched off.
class RankingsOffView extends StatelessWidget {
  const RankingsOffView({super.key});

  @override
  Widget build(BuildContext context) => const EmptyView(
    title: 'رتبه‌بندی فعلاً غیرفعال است',
    message: 'این بخش موقتاً از طرف مدیریت بسته شده است.',
    icon: KzIcons.lock,
  );
}

/// The rank section on the profile screen: current badge big, a strip of all
/// tiers (locked ones grey) and the entry to the full ladder.
class ProfileRankSection extends ConsumerWidget {
  const ProfileRankSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ladder = ref.watch(rankLadderProvider);
    if (rankingsDisabled(ref, ladder.error)) return const SizedBox.shrink();
    return switch (ladder) {
      AsyncValue(hasValue: true, :final value?) when !value.isEmpty => CurrentRankHero(
        ladder: value,
        showStrip: true,
        onViewAll: () => context.push(rankLadderRoute),
      ),
      AsyncValue(hasValue: true) => const SizedBox.shrink(),
      AsyncError(:final error) => GlassCard(
        key: const ValueKey('profile-rank-error'),
        radius: KzRadius.hero,
        bordered: false,
        padding: EdgeInsets.zero,
        child: ErrorView(
          error: error,
          onRetry: () {
            ref.invalidate(tiersProvider);
            ref.invalidate(myRankProvider);
          },
        ),
      ),
      _ => const GlassCard(
        key: ValueKey('profile-rank-loading'),
        radius: KzRadius.hero,
        bordered: false,
        padding: EdgeInsets.zero,
        child: SizedBox(height: 220, child: LoadingView(padding: EdgeInsets.zero)),
      ),
    };
  }
}

/// The player's own badge at the top of the leaderboard.
class LeaderboardMyRankCard extends ConsumerWidget {
  const LeaderboardMyRankCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ladder = ref.watch(rankLadderProvider).value;
    final current = ladder?.current;
    if (ladder == null || current == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: GlassCard(
        key: const ValueKey('leaderboard-my-rank'),
        padding: const EdgeInsets.fromLTRB(10, 8, 14, 10),
        strong: true,
        borderColor: const Color(0x664A86FF),
        onTap: () => context.push(rankLadderRoute),
        child: Row(
          children: [
            RankBadge(current, size: 72, glow: true),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          current.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: KzText.headline.copyWith(fontWeight: FontWeight.w800, height: 1.3),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const CurrentRankTag(),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${Fa.number(ladder.score)} امتیاز',
                    style: KzText.small.copyWith(color: KzColors.gold, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  RankProgress(ladder: ladder),
                ],
              ),
            ),
            const SizedBox(width: 6),
            const DirectionalIcon(KzIcons.chevronRight, size: 16, color: KzColors.textMuted),
          ],
        ),
      ),
    );
  }
}
