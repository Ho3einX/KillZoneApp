import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/providers.dart';
import '../../core/format/persian.dart';
import '../../data/models/home.dart';
import '../../data/models/misc.dart';
import '../../data/models/ranking.dart';
import '../../data/models/room.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/chips.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/header.dart';
import '../../ui/widgets/kz_coin.dart';
import '../../ui/widgets/media.dart';
import '../../ui/widgets/rank_badge.dart';
import '../../ui/widgets/room_card.dart';
import '../../ui/widgets/states.dart';
import '../notifications/unread_provider.dart';
import '../profile/profile_providers.dart';
import '../ranks/rank_ladder.dart';
import '../ranks/rank_widgets.dart';
import 'brand_bar.dart';
import '../../ui/icons.dart';

final homeProvider = FutureProvider.autoDispose<HomeData>((ref) async {
  final data = await ref.watch(roomsRepositoryProvider).home();
  ref.read(unreadCountProvider.notifier).set(data.unread.count);
  return data;
});

enum HomeRoomFilter { all, battleRoyale, multiplayer, free }

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  HomeRoomFilter _filter = HomeRoomFilter.all;

  Future<void> _refresh() async {
    ref.invalidate(meProvider);
    ref.invalidate(pendingInvitationsProvider);
    ref.invalidate(homeProvider);
    await ref.read(homeProvider.future);
  }

  List<Room> _rooms(HomeRooms rooms) => switch (_filter) {
    HomeRoomFilter.all => rooms.rooms(),
    HomeRoomFilter.battleRoyale => rooms.rooms(gameType: 'battle_royale'),
    HomeRoomFilter.multiplayer => rooms.rooms(gameType: 'multiplayer'),
    HomeRoomFilter.free => rooms.rooms().where((r) => r.isFree).toList(),
  };

  @override
  Widget build(BuildContext context) {
    final home = ref.watch(homeProvider);
    // No top SafeArea: the profile panel hangs from the very top of the
    // screen, under the status bar, and pads its own content instead.
    return KzRefresh(
      onRefresh: _refresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          AsyncSliverBody<HomeData>(
            value: home,
            onRetry: () => ref.invalidate(homeProvider),
            data: (data) => [
              SliverToBoxAdapter(child: _ProfilePanel(data: data)),
              if (data.announcements.isNotEmpty) SliverToBoxAdapter(child: _Announcements(items: data.announcements)),
              const SliverToBoxAdapter(child: SectionTitle('روم‌های شما', dotColor: KzColors.mint)),
              SliverToBoxAdapter(
                child: data.myActiveRooms.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: GlassCard(
                          child: Row(
                            children: [
                              const Icon(KzIcons.swords, color: KzColors.textMuted),
                              const SizedBox(width: 12),
                              Expanded(child: Text('هنوز در رومی ثبت‌نام نکرده‌اید.', style: KzText.bodyRegular)),
                              KzTextLinkButton(label: 'روم‌ها', onTap: () => context.go('/rooms')),
                            ],
                          ),
                        ),
                      )
                    : _RoomStrip(rooms: data.myActiveRooms),
              ),
              if (data.latestDeposits.isNotEmpty) ...[
                const SliverToBoxAdapter(child: SectionTitle('آخرین واریزی‌ها', dotColor: KzColors.gold)),
                SliverToBoxAdapter(child: _DepositStrip(items: data.latestDeposits)),
              ],
              SliverToBoxAdapter(
                child: SectionTitle(
                  'روم‌ها',
                  dotColor: KzColors.gold,
                  trailing: GestureDetector(
                    onTap: () => context.go('/rooms'),
                    child: const DirectionalIcon(KzIcons.chevronRight, size: 20, color: KzColors.textMuted),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: ChipBar<HomeRoomFilter>(
                  options: const [
                    (HomeRoomFilter.all, 'همه'),
                    (HomeRoomFilter.battleRoyale, 'بتل'),
                    (HomeRoomFilter.multiplayer, 'مولتی'),
                    (HomeRoomFilter.free, 'رایگان'),
                  ],
                  selected: _filter,
                  onChanged: (f) => setState(() => _filter = f),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 12)),
              SliverToBoxAdapter(
                child: Builder(
                  builder: (context) {
                    final rooms = _rooms(data.availableRooms);
                    if (rooms.isEmpty) {
                      return const EmptyView(
                        title: 'رومی برای نمایش نیست',
                        message: 'روم‌های جدید به‌زودی منتشر می‌شوند.',
                        icon: KzIcons.swords,
                      );
                    }
                    return _RoomStrip(rooms: rooms);
                  },
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 120)),
            ],
          ),
        ],
      ),
    );
  }
}

class KzTextLinkButton extends StatelessWidget {
  const KzTextLinkButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.all(6),
      child: Text(
        label,
        style: KzText.small.copyWith(color: KzColors.link, fontWeight: FontWeight.w700),
      ),
    ),
  );
}

/// Shape of the home profile panel: square where it meets the top of the
/// screen, a wide dome at the bottom.
const homePanelRadius = BorderRadius.vertical(bottom: Radius.circular(100));

/// Key of the home profile panel's decorated box, for tests.
const homePanelKey = ValueKey('home-profile-panel');

class _ProfilePanel extends ConsumerWidget {
  const _ProfilePanel({required this.data});

  final HomeData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final codmUid = ref.watch(meProvider.select((v) => v.value?.codmUid));
    // The home payload has no in-game name; the profile (/me) does.
    final gameName = ref.watch(meProvider.select((v) => v.value?.codmUsername));
    final profile = data.profile;
    final top = MediaQuery.paddingOf(context).top;
    final banners = data.banners.isNotEmpty;
    // The 100 px bottom curve eats into the corners: keep the content in
    // from the sides and lift it off the bottom so nothing is cut.
    return Container(
      key: homePanelKey,
      decoration: const BoxDecoration(
        borderRadius: homePanelRadius,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [KzColors.glassStrongTop, KzColors.glassBottom],
        ),
        boxShadow: [BoxShadow(color: Color(0x66000000), blurRadius: 18, offset: Offset(0, 8))],
      ),
      child: ClipRRect(
        borderRadius: homePanelRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.topRight,
                radius: 1.1,
                colors: [Color(0x610049D6), Color(0x000049D6)],
              ),
            ),
            child: CustomPaint(
              foregroundPainter: const _DomeEdgePainter(),
              child: Padding(
                padding: EdgeInsets.fromLTRB(24, top + 12, 24, banners ? 28 : 40),
                child: _panelContent(context, ref, profile, codmUid, gameName),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _panelContent(BuildContext context, WidgetRef ref, HomeProfile profile, String? codmUid, String? gameName) {
    final name = (gameName ?? '').trim().isNotEmpty ? gameName!.trim() : profile.name;
    return Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            // Narrow phones (320 px) get a smaller avatar; the pill takes
            // its natural width up to a cap and the name column the rest.
            final avatarSize = constraints.maxWidth < 300 ? 68.0 : 86.0;
            final pillMax = (constraints.maxWidth - avatarSize - 20) * 0.58;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: pillMax),
                  child: BalancePill(amount: data.wallet.available, onTap: () => context.push('/deposit')),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        name,
                        key: const ValueKey('home-game-name'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: KzText.headline,
                      ),
                      if (codmUid != null && codmUid.isNotEmpty)
                        GestureDetector(
                          onTap: () async {
                            await Clipboard.setData(ClipboardData(text: codmUid));
                            if (context.mounted) context.showSuccess('شناسهٔ بازی کپی شد.');
                          },
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(KzIcons.copy, size: 12, color: KzColors.textMuted),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  codmUid,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textDirection: TextDirection.ltr,
                                  style: KzText.caption,
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (profile.rank != null && !rankingsDisabled(ref))
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    '${Fa.number(profile.score)} امتیاز',
                                    maxLines: 1,
                                    style: KzText.small.copyWith(color: KzColors.gold, fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              HomeRankBadge(tier: profile.rank!),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                GestureDetector(
                  onTap: () => context.go('/profile'),
                  child: FramedAvatar(avatarKey: profile.avatar, size: avatarSize),
                ),
              ],
            );
          },
        ),
        if (data.banners.isNotEmpty) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 82,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              itemCount: data.banners.length,
              separatorBuilder: (_, _) => const SizedBox(width: 14),
              itemBuilder: (context, i) => _BannerBubble(banner: data.banners[i]),
            ),
          ),
        ],
      ],
    );
  }
}

/// The subtle stroke along the panel's curved bottom edge only; the top and
/// sides meet the screen edge with no line.
class _DomeEdgePainter extends CustomPainter {
  const _DomeEdgePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final r = homePanelRadius.bottomLeft.x.clamp(0.0, size.height).clamp(0.0, size.width / 2);
    final y = size.height - 0.375;
    final path = Path()
      ..moveTo(0, size.height - r)
      ..arcToPoint(Offset(r, y), radius: Radius.circular(r), clockwise: false)
      ..lineTo(size.width - r, y)
      ..arcToPoint(Offset(size.width, size.height - r), radius: Radius.circular(r), clockwise: false);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.75
        ..color = KzColors.edge,
    );
  }

  @override
  bool shouldRepaint(_DomeEdgePainter oldDelegate) => false;
}

/// The player's tier badge beside the home avatar; tapping it opens the rank
/// ladder. Unknown tiers get [RankBadge]'s generic badge.
class HomeRankBadge extends StatelessWidget {
  const HomeRankBadge({super.key, required this.tier, this.size = 32});

  final RankTier tier;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'رتبهٔ شما: ${tier.name}',
      hint: 'نمایش نردبان رتبه‌ها',
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('home-rank-badge'),
        behavior: HitTestBehavior.opaque,
        onTap: () => context.push(rankLadderRoute),
        child: RankBadge(tier, size: size, glow: true),
      ),
    );
  }
}

/// Wallet balance: «amount · coin · تومان» (read right to left) and the
/// deposit button.
class BalancePill extends StatelessWidget {
  const BalancePill({super.key, required this.amount, required this.onTap});

  final int amount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 34,
      padding: const EdgeInsetsDirectional.only(start: 10, end: 4),
      decoration: BoxDecoration(
        color: const Color(0x66000000),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: KzColors.edge, width: 0.75),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Semantics(
              label: 'موجودی ${Fa.toman(amount)}',
              excludeSemantics: true,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Row(
                  key: const ValueKey('balance-amount'),
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(Fa.number(amount), style: KzText.body.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(width: 3),
                    const KzCoin(size: 20),
                    const SizedBox(width: 3),
                    Text(
                      'تومان',
                      style: KzText.caption.copyWith(color: KzColors.gold, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Semantics(
            button: true,
            label: 'واریز',
            child: GestureDetector(
              onTap: onTap,
              child: Container(
                width: 26,
                height: 26,
                decoration: const BoxDecoration(shape: BoxShape.circle, gradient: KzColors.blueGradient),
                child: const Icon(KzIcons.plus, size: 16, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BannerBubble extends StatelessWidget {
  const _BannerBubble({required this.banner});

  final HomeBanner banner;

  Future<void> _open(BuildContext context) async {
    final action = banner.action;
    final value = action.value;
    switch (action.type) {
      case 'room' || 'tournament' when value != null:
        await context.push('/room/$value');
      case 'external_url' when value != null:
        final uri = Uri.tryParse(value);
        if (uri != null && uri.scheme == 'https') {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      case 'internal_screen' when value != null:
        final path = switch (value) {
          'wallet' => '/wallet',
          'rooms' => '/rooms',
          'tournaments' => '/tournaments',
          'leaderboard' || 'rankings' => '/leaderboard',
          'support' || 'tickets' => '/support',
          'profile' => '/profile',
          'notifications' => '/notifications',
          _ => null,
        };
        if (path != null && context.mounted) context.go(path);
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _open(context),
      child: SizedBox(
        width: 76,
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              padding: const EdgeInsets.all(2.5),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: [Color(0xFFFFF27A), Color(0xFFF5C400)]),
              ),
              child: ClipOval(
                child: ServerImage(fileId: banner.imageFileId, fallbackAsset: 'assets/images/banners/br_gold.webp'),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              banner.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: KzText.caption.copyWith(color: KzColors.text),
            ),
          ],
        ),
      ),
    );
  }
}

class _Announcements extends StatelessWidget {
  const _Announcements({required this.items});

  final List<Announcement> items;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Column(
        children: [
          for (final a in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GlassCard(
                tint: GlassTint.gold,
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(KzIcons.megaphone, color: KzColors.gold, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(a.title, style: KzText.bodyStrong),
                          const SizedBox(height: 2),
                          Text(a.body, style: KzText.small),
                        ],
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

class _RoomStrip extends StatelessWidget {
  const _RoomStrip({required this.rooms});

  final List<Room> rooms;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 236,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: rooms.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, i) => RoomMiniCard(room: rooms[i], onOpen: () => context.push('/room/${rooms[i].id}')),
      ),
    );
  }
}

class _DepositStrip extends StatelessWidget {
  const _DepositStrip({required this.items});

  final List<PublicDeposit> items;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 64,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final d = items[i];
          return GlassCard(
            radius: 16,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(shape: BoxShape.circle, gradient: KzColors.goldGradient),
                  child: const Icon(KzIcons.coins, color: Color(0xFF5A3A00), size: 20),
                ),
                const SizedBox(width: 10),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${d.name} · ${Fa.toman(d.amount)}',
                      textDirection: TextDirection.rtl,
                      style: KzText.small.copyWith(color: KzColors.gold, fontWeight: FontWeight.w700),
                    ),
                    Text(Fa.relative(d.approvedAt), style: KzText.caption),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
