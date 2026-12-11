import 'package:flutter_riverpod/flutter_riverpod.dart';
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
import '../../ui/widgets/rank_badge.dart';
import '../../ui/widgets/states.dart';
import '../home/brand_bar.dart';
import '../profile/profile_providers.dart';
import '../ranks/rank_ladder.dart';
import '../ranks/rank_widgets.dart';
import '../../ui/icons.dart';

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
            const SliverToBoxAdapter(child: LeaderboardMyRankCard()),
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
                      child: EmptyView(title: 'رده‌ای تعریف نشده است', icon: KzIcons.trophy),
                    )
                  else ...[
                    SliverToBoxAdapter(
                      child: ChipBar<int?>(
                        options: [for (final t in items) (t.id, t.name)],
                        leading: (id) {
                          final tier = items.where((t) => t.id == id).firstOrNull;
                          return tier == null ? null : RankBadge(tier, size: 22, animate: false);
                        },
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
                empty: const EmptyView(title: 'هنوز فصلی بایگانی نشده است', icon: KzIcons.history),
                itemBuilder: (context, s, _) => GlassCard(
                  onTap: () => context.push('/season/${s.id}'),
                  child: Row(
                    children: [
                      const Icon(KzIcons.trophy, color: KzColors.gold, size: 20),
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
    final me = ref.watch(meProvider).value;
    final myId = me?.id;
    return AsyncSliverBody<TierLeaderboard>(
      value: board,
      onRetry: () => ref.invalidate(tierLeaderboardProvider(tierId)),
      data: (b) {
        final items = [for (final e in b.items) e.withNameFor(myId, me?.codmUsername)];
        final top = items.take(3).toList();
        final rest = items.skip(3).toList();
        return [
          if (items.isEmpty)
            const SliverToBoxAdapter(
              child: EmptyView(title: 'هنوز بازیکنی در این رده نیست', icon: KzIcons.users),
            )
          else ...[
            SliverToBoxAdapter(
              child: Podium(entries: top, myId: myId),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              sliver: SliverList.separated(
                itemCount: rest.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, i) =>
                    LeaderRow(entry: rest[i], tierName: b.tier.name, isMe: myId != null && rest[i].id == myId),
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

/// Medal colours for the top three places.
abstract final class PodiumStyle {
  static LinearGradient gradientFor(int position) => switch (position) {
    1 => KzColors.goldGradient,
    2 => KzColors.silverGradient,
    _ => KzColors.bronzeGradient,
  };

  static Color colorFor(int position) => switch (position) {
    1 => KzColors.gold,
    2 => KzColors.silverTop,
    _ => KzColors.bronzeTop,
  };

  /// Pedestal height of a podium slot (1 = winner).
  static double stepHeight(int slot) => switch (slot) {
    1 => 92,
    2 => 68,
    _ => 50,
  };
}

/// The top three as a stepped podium: 1st in the centre and tallest, 2nd on
/// the start (right in RTL) side and lower, 3rd on the end side and lowest.
/// Slots follow list order so the podium always fills from the winner out.
class Podium extends StatelessWidget {
  const Podium({super.key, required this.entries, this.myId});

  final List<LeaderboardEntry> entries;
  final String? myId;

  @override
  Widget build(BuildContext context) {
    LeaderboardEntry? slot(int i) => i < entries.length ? entries[i] : null;
    final order = [(2, slot(1)), (1, slot(0)), (3, slot(2))];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final (place, e) in order)
            Expanded(
              child: e == null
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: _PodiumStep(entry: e, slot: place, isMe: myId != null && e.id == myId),
                    ),
            ),
        ],
      ),
    );
  }
}

class _PodiumStep extends StatelessWidget {
  const _PodiumStep({required this.entry, required this.slot, required this.isMe});

  final LeaderboardEntry entry;
  final int slot;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final first = slot == 1;
    final medal = PodiumStyle.colorFor(slot);
    final avatarSize = first ? 72.0 : 58.0;
    return GestureDetector(
      key: ValueKey('podium-${entry.id}'),
      behavior: HitTestBehavior.opaque,
      onTap: () => context.push('/player/${entry.id}'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (first) const Icon(KzIcons.trophy, color: KzColors.gold, size: 22),
          if (first) const SizedBox(height: 4),
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              ListAvatar(
                avatarKey: entry.avatar,
                frameKey: entry.avatarFrame,
                size: avatarSize,
                plain: PlayerAvatar(
                  avatarKey: entry.avatar,
                  name: entry.name,
                  size: avatarSize,
                  ring: isMe ? KzColors.blueGradient : PodiumStyle.gradientFor(slot),
                  ringWidth: first ? 3 : 2.5,
                  glow: (isMe ? KzColors.blueLight : medal).withValues(alpha: first ? 0.55 : 0.35),
                ),
              ),
              if (isMe) const Positioned(bottom: -8, child: _MeTag()),
            ],
          ),
          SizedBox(height: isMe ? 12 : 8),
          Text(
            entry.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: KzText.bodyStrong.copyWith(fontSize: first ? 14 : 13),
          ),
          Text(
            entry.score == null ? 'امتیاز پنهان' : '${Fa.number(entry.score!)} امتیاز',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KzText.caption.copyWith(color: first ? KzColors.gold : KzColors.link, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            key: ValueKey('podium-step-$slot'),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
            child: Container(
              height: PodiumStyle.stepHeight(slot),
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    medal.withValues(alpha: first ? 0.30 : 0.22),
                    const Color(0x0AFFFFFF),
                  ],
                ),
                border: Border.all(color: KzColors.edgeSoft),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 3,
                    child: DecoratedBox(decoration: BoxDecoration(gradient: PodiumStyle.gradientFor(slot))),
                  ),
                  ShaderMask(
                    blendMode: BlendMode.srcIn,
                    shaderCallback: (rect) => PodiumStyle.gradientFor(slot).createShader(rect),
                    child: Text(
                      Fa.digits(entry.position),
                      style: KzText.display.copyWith(fontSize: first ? 40 : (slot == 2 ? 32 : 26), height: 1),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MeTag extends StatelessWidget {
  const _MeTag();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      decoration: BoxDecoration(gradient: KzColors.blueGradient, borderRadius: BorderRadius.circular(KzRadius.pill)),
      child: Text(
        'شما',
        style: KzText.caption.copyWith(color: Colors.white, fontWeight: FontWeight.w800, height: 1.4),
      ),
    );
  }
}

/// A rank tier label, e.g. «طلا».
class TierPill extends StatelessWidget {
  const TierPill({super.key, required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      decoration: BoxDecoration(
        color: const Color(0x1F4A86FF),
        borderRadius: BorderRadius.circular(KzRadius.pill),
        border: Border.all(color: const Color(0x404A86FF)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (RankBadgeAssets.artForName(name) == null)
            const Icon(KzIcons.shield, size: 11, color: KzColors.link)
          else
            RankBadge.named(name, size: 15),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: KzText.caption.copyWith(color: KzColors.link, fontWeight: FontWeight.w600, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _RankBadge extends StatelessWidget {
  const _RankBadge({required this.position});

  final int position;

  @override
  Widget build(BuildContext context) {
    final medal = position >= 1 && position <= 3;
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(11),
        gradient: medal ? PodiumStyle.gradientFor(position) : null,
        color: medal ? null : const Color(0x14FFFFFF),
        border: Border.all(color: medal ? const Color(0x33FFFFFF) : KzColors.edge),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Text(
            Fa.digits(position),
            style: KzText.bodyStrong.copyWith(
              color: medal ? const Color(0xFF1A1206) : KzColors.text,
              fontWeight: FontWeight.w800,
              height: 1.1,
            ),
          ),
        ),
      ),
    );
  }
}

class LeaderRow extends StatelessWidget {
  const LeaderRow({super.key, required this.entry, this.tierName, this.isMe = false});

  final LeaderboardEntry entry;

  /// Tier label for boards where the whole list is one tier; an entry's own
  /// `rank_name` wins when the API sends it.
  final String? tierName;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final tier = entry.rankName ?? tierName;
    return GlassCard(
      key: ValueKey('leader-row-${entry.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      tint: isMe ? GlassTint.blue : GlassTint.none,
      borderColor: isMe ? const Color(0x994A86FF) : null,
      onTap: () => context.push('/player/${entry.id}'),
      child: Row(
        children: [
          _RankBadge(position: entry.position),
          const SizedBox(width: 10),
          ListAvatar(
            avatarKey: entry.avatar,
            frameKey: entry.avatarFrame,
            size: 40,
            plain: PlayerAvatar(
              avatarKey: entry.avatar,
              name: entry.name,
              size: 40,
              ring: isMe ? KzColors.blueGradient : null,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(entry.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: KzText.bodyStrong),
                    ),
                    if (isMe) ...[const SizedBox(width: 6), const _MeTag()],
                  ],
                ),
                if (tier != null && tier.isNotEmpty) ...[const SizedBox(height: 2), TierPill(name: tier)],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                entry.score == null ? '—' : Fa.number(entry.score!),
                style: KzText.headline.copyWith(color: KzColors.link, fontWeight: FontWeight.w800, height: 1.2),
              ),
              Text(entry.score == null ? 'پنهان' : 'امتیاز', style: KzText.caption.copyWith(height: 1.2)),
            ],
          ),
        ],
      ),
    );
  }
}
