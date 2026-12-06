import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/format/persian.dart';
import '../../data/models/ranking.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/chips.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/media.dart';
import '../../ui/widgets/paged_list.dart';
import '../../ui/widgets/states.dart';
import '../home/brand_bar.dart';
import '../profile/profile_providers.dart';

final tiersProvider = FutureProvider.autoDispose<List<RankTier>>(
  (ref) => ref.watch(rankingsRepositoryProvider).tiers(),
);

final currentSeasonProvider = FutureProvider.autoDispose<Season>(
  (ref) => ref.watch(rankingsRepositoryProvider).currentSeason(),
);

final tierLeaderboardProvider = FutureProvider.autoDispose.family<TierLeaderboard, int>(
  (ref, id) => ref.watch(rankingsRepositoryProvider).tierLeaderboard(id),
);

class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  ConsumerState<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends ConsumerState<LeaderboardScreen> {
  int _tab = 0;
  int? _tierId;
  PagedController<Season>? _seasons;

  @override
  void dispose() {
    _seasons?.dispose();
    super.dispose();
  }

  PagedController<Season> get _seasonController {
    final repo = ref.read(rankingsRepositoryProvider);
    return _seasons ??= PagedController<Season>((page, _) => repo.seasons(page: page))..refresh();
  }

  Future<void> _refresh() async {
    ref.invalidate(currentSeasonProvider);
    ref.invalidate(myRankProvider);
    if (_tab == 1) {
      await _seasonController.refresh();
      return;
    }
    ref.invalidate(tiersProvider);
    final id = _tierId;
    if (id == null) return;
    ref.invalidate(tierLeaderboardProvider(id));
    await ref.read(tierLeaderboardProvider(id).future);
  }

  @override
  Widget build(BuildContext context) {
    final tiers = ref.watch(tiersProvider);
    final season = ref.watch(currentSeasonProvider);
    final myRank = ref.watch(myRankProvider);
    final defaultTier = myRank.value?.tier?.id ?? tiers.value?.firstOrNull?.id;
    final tierId = _tierId ?? defaultTier;
    return SafeArea(
      bottom: false,
      child: KzRefresh(
        onRefresh: _refresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            const SliverToBoxAdapter(child: BrandBar()),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Text('رتبه‌بندی', style: KzText.title.copyWith(fontSize: 24)),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SegmentedTabs(
                  labels: const ['فصل جاری', 'فصل‌های گذشته'],
                  selected: _tab,
                  onChanged: (i) => setState(() => _tab = i),
                ),
              ),
            ),
            if (_tab == 0) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                  child: Text(switch (season) {
                    AsyncData(:final value) => '${value.name} · ${Fa.date(value.startsAt)} تا ${Fa.date(value.endsAt)}',
                    _ => ' ',
                  }, style: KzText.small.copyWith(color: KzColors.text)),
                ),
              ),
              AsyncSliverBody<List<RankTier>>(
                value: tiers,
                onRetry: () => ref.invalidate(tiersProvider),
                data: (items) => [
                  if (items.isEmpty)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyView(title: 'رده‌ای تعریف نشده است', icon: FLucideIcons.trophy),
                    )
                  else ...[
                    SliverToBoxAdapter(
                      child: ChipBar<int?>(
                        options: [for (final t in items) (t.id, t.name)],
                        selected: tierId,
                        onChanged: (id) => setState(() => _tierId = id),
                      ),
                    ),
                    if (tierId != null) _TierBoard(tierId: tierId, myRank: myRank.value),
                  ],
                ],
              ),
            ] else
              PagedSliverList<Season>(
                controller: _seasonController,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 120),
                empty: const EmptyView(title: 'هنوز فصلی بایگانی نشده است', icon: FLucideIcons.history),
                itemBuilder: (context, s, _) => GlassCard(
                  onTap: () => context.push('/season/${s.id}'),
                  child: Row(
                    children: [
                      const Icon(FLucideIcons.trophy, color: KzColors.gold, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.name, style: KzText.bodyStrong),
                            Text('${Fa.date(s.startsAt)} تا ${Fa.date(s.endsAt)}', style: KzText.caption),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TierBoard extends ConsumerWidget {
  const _TierBoard({required this.tierId, required this.myRank});

  final int tierId;
  final MyRank? myRank;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(tierLeaderboardProvider(tierId));
    return AsyncSliverBody<TierLeaderboard>(
      value: board,
      onRetry: () => ref.invalidate(tierLeaderboardProvider(tierId)),
      data: (b) {
        final top = b.items.take(3).toList();
        final rest = b.items.skip(3).toList();
        return [
          if (b.items.isEmpty)
            const SliverToBoxAdapter(
              child: EmptyView(title: 'هنوز بازیکنی در این رده نیست', icon: FLucideIcons.users),
            )
          else ...[
            SliverToBoxAdapter(child: Podium(entries: top)),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              sliver: SliverList.separated(
                itemCount: rest.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, i) => LeaderRow(entry: rest[i]),
              ),
            ),
          ],
          if (myRank != null && myRank!.tier?.id == tierId)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: GlassCard(
                  tint: GlassTint.blue,
                  borderColor: const Color(0x804A86FF),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('رتبهٔ شما', style: KzText.caption),
                            Text(
                              myRank!.positionInTier == null
                                  ? '—'
                                  : '#${Fa.digits(myRank!.positionInTier!)} در ${myRank!.tier!.name}',
                              style: KzText.bodyStrong,
                            ),
                            if (myRank!.nextTier != null && myRank!.pointsToNextTier != null)
                              Text(
                                '${Fa.number(myRank!.pointsToNextTier!)} امتیاز تا ${myRank!.nextTier!.name}',
                                style: KzText.caption,
                              ),
                          ],
                        ),
                      ),
                      Text(
                        '${Fa.number(myRank!.score)} امتیاز',
                        style: KzText.headline.copyWith(color: KzColors.link, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 120)),
        ];
      },
    );
  }
}

class Podium extends StatelessWidget {
  const Podium({super.key, required this.entries});

  final List<LeaderboardEntry> entries;

  @override
  Widget build(BuildContext context) {
    LeaderboardEntry? at(int position) => entries.where((e) => e.position == position).firstOrNull;
    final order = [at(2), at(1), at(3)];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final e in order)
            Expanded(
              child: e == null
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: _PodiumCard(entry: e),
                    ),
            ),
        ],
      ),
    );
  }
}

class _PodiumCard extends StatelessWidget {
  const _PodiumCard({required this.entry});

  final LeaderboardEntry entry;

  @override
  Widget build(BuildContext context) {
    final first = entry.position == 1;
    final gradient = switch (entry.position) {
      1 => KzColors.goldGradient,
      2 => KzColors.silverGradient,
      _ => KzColors.bronzeGradient,
    };
    return GestureDetector(
      onTap: () => context.push('/player/${entry.id}'),
      child: GlassCard(
        tint: first ? GlassTint.gold : GlassTint.none,
        borderColor: first ? const Color(0x80FFC53D) : null,
        padding: EdgeInsets.fromLTRB(8, first ? 18 : 12, 8, 14),
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                KzAvatar(avatarKey: entry.avatar, size: first ? 64 : 56),
                PositionedDirectional(
                  bottom: -4,
                  start: -2,
                  child: Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: gradient,
                      border: Border.all(color: KzColors.background, width: 1.5),
                    ),
                    child: Text(
                      Fa.digits(entry.position),
                      style: KzText.caption.copyWith(
                        color: const Color(0xFF1A1206),
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(entry.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: KzText.bodyStrong),
            Text(
              entry.score == null ? 'امتیاز پنهان' : '${Fa.number(entry.score!)} امتیاز',
              style: KzText.caption.copyWith(color: first ? KzColors.gold : KzColors.link, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class LeaderRow extends StatelessWidget {
  const LeaderRow({super.key, required this.entry});

  final LeaderboardEntry entry;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      onTap: () => context.push('/player/${entry.id}'),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text(Fa.digits(entry.position), style: KzText.bodyStrong.copyWith(color: KzColors.textMuted)),
          ),
          KzAvatar(avatarKey: entry.avatar, size: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: KzText.bodyStrong),
                if (entry.rankName != null) Text(entry.rankName!, style: KzText.caption),
              ],
            ),
          ),
          Text(
            entry.score == null ? '—' : Fa.number(entry.score!),
            style: KzText.headline.copyWith(color: KzColors.link, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}
