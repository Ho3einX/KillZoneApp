import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart' hide Badge;

import '../../app/session.dart';
import '../../core/format/persian.dart';
import '../../data/models/misc.dart';
import '../../data/models/ranking.dart';
import '../../data/models/user.dart';
import '../../ui/player_name_text.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/chips.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/media.dart';
import 'frames_screen.dart';
import '../../ui/widgets/rank_badge.dart';
import '../../ui/widgets/stat_icon.dart';
import '../../ui/widgets/states.dart';
import '../home/brand_bar.dart';
import '../ranks/rank_ladder.dart';
import '../ranks/rank_widgets.dart';
import 'profile_providers.dart';
import '../../ui/icons.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final ok = await confirmAction(
      context,
      title: 'خروج از حساب',
      message: 'از این دستگاه خارج می‌شوید.',
      confirmLabel: 'خروج',
      destructive: true,
    );
    if (ok) await ref.read(sessionProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    final rank = ref.watch(myRankProvider);
    final badges = ref.watch(myBadgesProvider);
    final invites = ref.watch(pendingInvitationsProvider.select((v) => v.value?.length ?? 0));
    final publicMe = me.hasValue ? ref.watch(publicProfileProvider(me.requireValue.id)) : null;
    return SafeArea(
      bottom: false,
      child: KzRefresh(
        onRefresh: () async {
          ref.invalidate(myRankProvider);
          ref.invalidate(tiersProvider);
          ref.invalidate(myBadgesProvider);
          ref.invalidate(pendingInvitationsProvider);
          final user = await ref.refresh(meProvider.future);
          ref.invalidate(publicProfileProvider(user.id));
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            const SliverToBoxAdapter(child: BrandBar()),
            AsyncSliverBody<Me>(
              value: me,
              onRetry: () => ref.invalidate(meProvider),
              data: (user) => [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
                  sliver: SliverList.list(
                    children: [
                      _Hero(user: user, rank: rank.value),
                      const SizedBox(height: 12),
                      const ProfileRankSection(),
                      const SizedBox(height: 12),
                      _Stats(
                        user: user,
                        rank: rank.value,
                        publicProfile: publicMe?.value,
                        badges: badges.value?.length,
                      ),
                      const SizedBox(height: 14),
                      MenuGroup(
                        items: [
                          MenuItem(icon: KzIcons.swords, label: 'روم‌های فعال', onTap: () => context.push('/my-rooms')),
                          MenuItem(
                            icon: KzIcons.history,
                            label: 'تاریخچهٔ بازی‌ها و امتیاز',
                            onTap: () => context.push('/match-history'),
                          ),
                          MenuItem(icon: KzIcons.medal, label: 'تورنمنت‌ها', onTap: () => context.push('/tournaments')),
                          MenuItem(icon: KzIcons.users, label: 'تیم‌های من', onTap: () => context.push('/teams')),
                          MenuItem(
                            icon: KzIcons.userPlus,
                            label: 'دعوت‌های تیمی',
                            badge: invites,
                            onTap: () => context.push('/team-inbox'),
                          ),
                          MenuItem(
                            icon: KzIcons.creditCard,
                            label: 'کارت بانکی',
                            onTap: () => context.push('/bank-card'),
                          ),
                          MenuItem(icon: KzIcons.lifeBuoy, label: 'پشتیبانی', onTap: () => context.push('/support')),
                          MenuItem(icon: KzIcons.award, label: 'قاب آواتار', onTap: () => context.push(framesRoute)),
                          MenuItem(
                            icon: KzIcons.pencil,
                            label: 'ویرایش پروفایل',
                            onTap: () => context.push('/edit-profile'),
                          ),
                          MenuItem(icon: KzIcons.shield, label: 'حریم خصوصی', onTap: () => context.push('/privacy')),
                          MenuItem(icon: KzIcons.settings, label: 'تنظیمات', onTap: () => context.push('/settings')),
                        ],
                      ),
                      const SizedBox(height: 14),
                      KzButton(
                        label: 'خروج از حساب',
                        icon: KzIcons.logOut,
                        variant: KzButtonVariant.danger,
                        onPressed: () => _logout(context, ref),
                      ),
                      const SizedBox(height: 14),
                      _GameAccount(user: user),
                      if (badges.value?.isNotEmpty ?? false) ...[
                        const SizedBox(height: 14),
                        BadgeStrip(badges: badges.requireValue),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.user, required this.rank});

  final Me user;
  final MyRank? rank;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      radius: KzRadius.hero,
      tint: GlassTint.blue,
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'KILLZONE',
                          textDirection: TextDirection.ltr,
                          style: KzText.latinMono.copyWith(color: KzColors.textMuted, letterSpacing: 2),
                        ),
                        const SizedBox(width: 8),
                        StatusPill(label: user.statusLabel.isEmpty ? 'بازیکن' : user.statusLabel, color: KzColors.mint),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      user.codmUsername,
                      key: const ValueKey('profile-game-name'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: KzText.title.copyWith(fontSize: 24, fontWeight: FontWeight.w800),
                    ),
                    Text(Fa.digits(user.phone), style: KzText.caption),
                    const SizedBox(height: 4),
                    GestureDetector(
                      onTap: () async {
                        await Clipboard.setData(ClipboardData(text: user.id));
                        if (context.mounted) {
                          context.showSuccess('شناسهٔ بازیکن کپی شد؛ برای دعوت به نشستن تیمی بفرستید.');
                        }
                      },
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(KzIcons.copy, size: 13, color: KzColors.textMuted),
                          const SizedBox(width: 4),
                          Text('کپی شناسهٔ بازیکن', style: KzText.caption.copyWith(color: KzColors.textMuted)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              FramedAvatar(avatarKey: user.avatar, frameKey: user.avatarFrame, size: 100),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _MiniStat(label: GameNameText.label, value: user.codmUsername),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MiniStat(
                  label: 'رده',
                  value: rank?.tier?.name ?? '—',
                  child: rank?.tier == null
                      ? null
                      : RankBadge(rank!.tier!, key: const ValueKey('profile-hero-rank-badge'), size: 28),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MiniStat(
                  label: 'رتبه',
                  value: rank?.positionInTier == null ? '—' : '#${Fa.digits(rank!.positionInTier!)}',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value, this.child});

  final String label;
  final String value;

  /// Shown instead of [value], such as the animated rank badge.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: const Color(0x14FFFFFF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: KzColors.edgeSoft),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(label, style: KzText.caption.copyWith(fontSize: 9.5)),
          child ??
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KzText.small.copyWith(color: KzColors.text, fontWeight: FontWeight.w700),
              ),
        ],
      ),
    );
  }
}

/// A profile stat: an icon chip and label on top, the value under them.
///
/// Give [stat] for the glossy score / game / rank chip ([KzStatIcon]), or
/// [icon] for a plain glyph. [child] replaces the [value] text, e.g. with the
/// animated rank badge; [value] then stays as its spoken label.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    this.icon,
    this.stat,
    required this.label,
    required this.value,
    this.color = KzColors.text,
    this.child,
  }) : assert(icon != null || stat != null, 'StatTile needs an icon or a stat');

  final IconData? icon;
  final KzStat? stat;
  final String label;
  final String value;
  final Color color;
  final Widget? child;

  /// Height of the value row; the rank badge fills it.
  static const valueHeight = 34.0;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (stat != null) KzStatIcon(stat!, size: 26) else Icon(icon, size: 18, color: KzColors.link),
              const SizedBox(width: 7),
              Expanded(
                child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: KzText.caption),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: valueHeight,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child:
                  child ??
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KzText.headline.copyWith(color: color, fontWeight: FontWeight.w800),
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Stats extends StatelessWidget {
  const _Stats({required this.user, required this.rank, required this.publicProfile, required this.badges});

  final Me user;
  final MyRank? rank;
  final PublicProfile? publicProfile;
  final int? badges;

  @override
  Widget build(BuildContext context) {
    final tiles = [
      StatTile(stat: KzStat.score, label: 'امتیاز', value: Fa.number(rank?.score ?? user.score), color: KzColors.gold),
      StatTile(
        stat: KzStat.game,
        label: 'بازی تکمیل‌شده',
        value: publicProfile?.completedMatches == null ? '—' : Fa.number(publicProfile!.completedMatches!),
      ),
      StatTile(icon: KzIcons.award, label: 'نشان‌ها', value: badges == null ? '—' : Fa.number(badges!)),
      StatTile(
        stat: KzStat.rank,
        label: 'تا ردهٔ بعد',
        value: rank?.pointsToNextTier == null
            ? '—'
            : rank?.nextTier == null
            ? Fa.number(rank!.pointsToNextTier!)
            : '${Fa.number(rank!.pointsToNextTier!)} تا ${rank!.nextTier!.name}',
        child: rank?.nextTier == null || rank?.pointsToNextTier == null
            ? null
            : _PointsToTier(points: rank!.pointsToNextTier!, tier: rank!.nextTier!),
      ),
    ];
    return GridView(
      padding: EdgeInsets.zero,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        mainAxisExtent: 94,
      ),
      children: tiles,
    );
  }
}

/// «۱۲۰ ← [next badge]»: points still needed, then the badge they unlock.
class _PointsToTier extends StatelessWidget {
  const _PointsToTier({required this.points, required this.tier});

  final int points;
  final RankTier tier;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            Fa.number(points),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KzText.headline.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(width: 6),
        const Icon(KzIcons.arrowLeft, size: 13, color: KzColors.textMuted),
        const SizedBox(width: 4),
        RankBadge(tier, key: const ValueKey('profile-next-rank-badge'), size: StatTile.valueHeight),
      ],
    );
  }
}

class _GameAccount extends StatelessWidget {
  const _GameAccount({required this.user});

  final Me user;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('حساب بازی', style: KzText.section),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(KzIcons.gamepad2, color: KzColors.link, size: 20),
              const SizedBox(width: 10),
              Text(user.codmUsername, style: KzText.bodyStrong),
              const Spacer(),
              Text('CODM · ${user.codmUid}', textDirection: TextDirection.ltr, style: KzText.caption),
            ],
          ),
        ],
      ),
    );
  }
}

class BadgeStrip extends StatelessWidget {
  const BadgeStrip({super.key, required this.badges});

  final List<Badge> badges;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('دستاوردها', style: KzText.section),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final b in badges)
                Tooltip(
                  message: b.description ?? b.name,
                  child: Container(
                    height: 34,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: const Color(0x1FFFC53D),
                      borderRadius: BorderRadius.circular(17),
                      border: Border.all(color: const Color(0x66FFC53D)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(KzIcons.award, size: 16, color: KzColors.gold),
                        const SizedBox(width: 6),
                        Text(
                          b.name,
                          style: KzText.small.copyWith(color: KzColors.gold, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
