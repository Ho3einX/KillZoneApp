import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/format/persian.dart';
import '../../data/models/ranking.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/header.dart';
import '../../ui/widgets/paged_list.dart';
import '../../ui/widgets/rank_badge.dart';
import '../../ui/widgets/stat_icon.dart';
import '../../ui/widgets/states.dart';
import 'profile_providers.dart';
import 'profile_screen.dart';
import '../../ui/icons.dart';

String scoreReasonLabel(ScoreChange c) => switch (c.source) {
  'result' => 'نتیجهٔ روم',
  'result_reversal' => 'اصلاح نتیجه',
  'rollover' => 'شروع فصل جدید',
  'manual' => 'اصلاح توسط مدیر',
  _ => 'تغییر امتیاز',
};

class MatchHistoryScreen extends ConsumerStatefulWidget {
  const MatchHistoryScreen({super.key});

  @override
  ConsumerState<MatchHistoryScreen> createState() => _MatchHistoryScreenState();
}

class _MatchHistoryScreenState extends ConsumerState<MatchHistoryScreen> {
  late final PagedController<ScoreChange> _paged;

  @override
  void initState() {
    super.initState();
    final repo = ref.read(rankingsRepositoryProvider);
    _paged = PagedController<ScoreChange>((page, _) => repo.scoreHistory(page: page))..refresh();
  }

  @override
  void dispose() {
    _paged.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider).value;
    final publicMe = me == null ? null : ref.watch(publicProfileProvider(me.id)).value;
    final rank = ref.watch(myRankProvider).value;
    return KzScaffold(
      body: Column(
        children: [
          const KzHeader(title: 'تاریخچهٔ بازی‌ها'),
          Expanded(
            child: KzRefresh(
              onRefresh: () async {
                ref.invalidate(myRankProvider);
                if (me != null) ref.invalidate(publicProfileProvider(me.id));
                await _paged.refresh();
              },
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    sliver: SliverGrid.count(
                      crossAxisCount: 3,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 1.05,
                      children: [
                        StatTile(
                          stat: KzStat.game,
                          label: 'بازی',
                          value: publicMe?.completedMatches == null ? '—' : Fa.number(publicMe!.completedMatches!),
                        ),
                        StatTile(
                          stat: KzStat.score,
                          label: 'امتیاز',
                          value: rank == null ? '—' : Fa.number(rank.score),
                          color: KzColors.gold,
                        ),
                        StatTile(
                          stat: KzStat.rank,
                          label: 'رده',
                          value: rank?.tier?.name ?? '—',
                          child: rank?.tier == null ? null : RankBadge(rank!.tier!, size: StatTile.valueHeight),
                        ),
                      ],
                    ),
                  ),
                  if (publicMe != null && publicMe.recentMatches.isNotEmpty) ...[
                    const SliverToBoxAdapter(child: SectionTitle('آخرین بازی‌های تکمیل‌شده')),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      sliver: SliverList.separated(
                        itemCount: publicMe.recentMatches.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, i) {
                          final m = publicMe.recentMatches[i];
                          return GlassCard(
                            onTap: () => context.push('/room/${m.roomId}/results'),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            child: Row(
                              children: [
                                const Icon(KzIcons.flag, size: 18, color: KzColors.link),
                                const SizedBox(width: 10),
                                Expanded(child: Text(m.roomName, style: KzText.bodyStrong)),
                                Text(Fa.dateTime(m.completedAt), style: KzText.caption),
                                const SizedBox(width: 6),
                                const DirectionalIcon(KzIcons.chevronRight, size: 16, color: KzColors.textMuted),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                  const SliverToBoxAdapter(child: SectionTitle('تغییرات امتیاز')),
                  PagedSliverList<ScoreChange>(
                    controller: _paged,
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                    separator: 8,
                    empty: const EmptyView(
                      icon: KzIcons.history,
                      title: 'هنوز تغییری در امتیاز شما ثبت نشده است',
                      message: 'پس از انتشار نتایج بازی‌ها، امتیازها اینجا نمایش داده می‌شوند.',
                    ),
                    itemBuilder: (context, c, _) => _ScoreTile(change: c),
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

class _ScoreTile extends StatelessWidget {
  const _ScoreTile({required this.change});

  final ScoreChange change;

  @override
  Widget build(BuildContext context) {
    final up = change.delta >= 0;
    final color = up ? KzColors.mint : KzColors.redLight;
    return GlassCard(
      onTap: change.roomId == null ? null : () => context.push('/room/${change.roomId}/results'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.15)),
            child: Icon(up ? KzIcons.trendingUp : KzIcons.trendingDown, size: 18, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(scoreReasonLabel(change), style: KzText.bodyStrong),
                Text(
                  '${Fa.number(change.previousScore)} ← ${Fa.number(change.newScore)} · ${Fa.dateTime(change.createdAt)}',
                  style: KzText.caption,
                ),
              ],
            ),
          ),
          Text(
            '${up ? '+' : '−'}${Fa.number(change.delta.abs())}',
            style: KzText.headline.copyWith(color: color, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}
