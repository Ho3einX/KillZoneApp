import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/persian.dart';
import '../../core/network/api_exception.dart';
import '../../data/models/user.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/chips.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/header.dart';
import '../../ui/widgets/media.dart';
import '../../ui/widgets/rank_badge.dart';
import '../../ui/widgets/stat_icon.dart';
import '../../ui/widgets/states.dart';
import 'profile_providers.dart';
import 'profile_screen.dart';
import '../../ui/icons.dart';

class PlayerProfileScreen extends ConsumerWidget {
  const PlayerProfileScreen({super.key, required this.userId});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(publicProfileProvider(userId));
    final missing = profile.error is ApiException && (profile.error! as ApiException).statusCode == 404;
    return KzScaffold(
      body: Column(
        children: [
          const KzHeader(title: 'پروفایل بازیکن'),
          Expanded(
            child: KzRefresh(
              onRefresh: () => ref.refresh(publicProfileProvider(userId).future),
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  if (missing)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyView(icon: KzIcons.userX, title: 'این بازیکن پیدا نشد'),
                    )
                  else
                    AsyncSliverBody<PublicProfile>(
                      value: profile,
                      onRetry: () => ref.invalidate(publicProfileProvider(userId)),
                      data: (p) => [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                          sliver: SliverList.list(
                            children: [
                              GlassCard(
                                radius: KzRadius.hero,
                                padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                                child: Column(
                                  children: [
                                    ListAvatar(
                                      plain: KzAvatar(avatarKey: p.avatar, size: 92, ringColor: KzColors.mint),
                                      avatarKey: p.avatar,
                                      frameKey: p.avatarFrame,
                                      size: 92,
                                    ),
                                    const SizedBox(height: 10),
                                    Text(p.name, style: KzText.title.copyWith(fontWeight: FontWeight.w800)),
                                    if (p.rank != null) ...[
                                      const SizedBox(height: 2),
                                      RankBadge(
                                        p.rank!,
                                        key: const ValueKey('player-rank-badge'),
                                        size: 88,
                                        glow: true,
                                      ),
                                    ],
                                    if (p.joinedAt != null) ...[
                                      const SizedBox(height: 4),
                                      StatusPill(label: 'عضویت ${Fa.date(p.joinedAt)}', color: KzColors.textMuted),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: StatTile(
                                      stat: KzStat.score,
                                      label: 'امتیاز',
                                      value: p.score == null ? 'پنهان' : Fa.number(p.score!),
                                      color: KzColors.gold,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: StatTile(
                                      stat: KzStat.game,
                                      label: 'بازی',
                                      value: p.completedMatches == null ? 'پنهان' : Fa.number(p.completedMatches!),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: StatTile(
                                      stat: KzStat.rank,
                                      label: 'رده',
                                      value: p.rank?.name ?? 'پنهان',
                                      child: p.rank == null ? null : RankBadge(p.rank!, size: StatTile.valueHeight),
                                    ),
                                  ),
                                ],
                              ),
                              if (p.codmUid != null) ...[
                                const SizedBox(height: 12),
                                GlassCard(
                                  child: Row(
                                    children: [
                                      Text('شناسه کاربری بازیکن', style: KzText.section),
                                      const Spacer(),
                                      Text('${p.codmUid}', textDirection: TextDirection.ltr, style: KzText.small),
                                    ],
                                  ),
                                ),
                              ],
                              if (p.badges != null && p.badges!.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                BadgeStrip(badges: p.badges!),
                              ],
                              if (p.recentMatches.isNotEmpty) ...[
                                const SectionTitle('آخرین بازی‌ها', padding: EdgeInsets.fromLTRB(4, 18, 4, 10)),
                                for (final m in p.recentMatches)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: GlassCard(
                                      onTap: () => context.push('/room/${m.roomId}/results'),
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                      child: Row(
                                        children: [
                                          Expanded(child: Text(m.roomName, style: KzText.bodyStrong)),
                                          Text(Fa.date(m.completedAt), style: KzText.caption),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ],
                          ),
                        ),
                      ],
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
