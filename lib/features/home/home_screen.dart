import 'dart:math' as math;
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
import 'quick_actions.dart';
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
              const SliverToBoxAdapter(child: HomeQuickActions()),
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

/// Shape of the home profile panel: a full-width rectangle, square where it
/// meets the top of the screen, gently rounded at the bottom.
const homePanelRadius = BorderRadius.vertical(bottom: Radius.circular(28));

/// Key of the home profile panel's decorated box, for tests.
const homePanelKey = ValueKey('home-profile-panel');

/// Spacing inside the home profile panel, on an 8 pt grid.
abstract final class _PanelSpace {
  static const side = 16.0;
  static const top = 16.0;
  static const bottom = 24.0;
  static const bottomWithBanners = 16.0;
  static const avatarGap = 16.0;
  static const pillGap = 8.0;
  static const bannersTop = 16.0;
  static const bannerGap = 8.0;
}

class _ProfilePanel extends ConsumerWidget {
  const _ProfilePanel({required this.data});

  final HomeData data;

  static const _rankBadgeSize = 28.0;

  /// Whether a name's first letter is Latin rather than Persian/Arabic.
  static final _latinFirst = RegExp(r'^[^A-Za-z\u0600-\u06FF]*[A-Za-z]');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final codmUid = ref.watch(meProvider.select((v) => v.value?.codmUid));
    // The home payload has no in-game name; the profile (/me) does.
    final gameName = ref.watch(meProvider.select((v) => v.value?.codmUsername));
    final profile = data.profile;
    final top = MediaQuery.paddingOf(context).top;
    final banners = data.banners.isNotEmpty;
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
              foregroundPainter: const _PanelEdgePainter(),
              child: Padding(
                padding: EdgeInsets.only(
                  top: top + _PanelSpace.top,
                  bottom: banners ? _PanelSpace.bottomWithBanners : _PanelSpace.bottom,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: _PanelSpace.side),
                      child: _header(context, ref, profile, codmUid, gameName),
                    ),
                    if (banners) ...[const SizedBox(height: _PanelSpace.bannersTop), _BannerRow(banners: data.banners)],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Avatar, the player's name, game ID and rank, and the balance pill.
  Widget _header(BuildContext context, WidgetRef ref, HomeProfile profile, String? codmUid, String? gameName) {
    final name = (gameName ?? '').trim().isNotEmpty ? gameName!.trim() : profile.name;
    final hasUid = codmUid != null && codmUid.isNotEmpty;
    final hasRank = profile.rank != null && !rankingsDisabled(ref);
    final scoreText = '${Fa.number(profile.score)} امتیاز';
    final scoreStyle = KzText.small.copyWith(color: KzColors.gold, fontWeight: FontWeight.w700);
    final idStyle = KzText.caption.copyWith(height: 1.4);
    return LayoutBuilder(
      builder: (context, constraints) {
        // Narrow phones (320 px) get a smaller avatar. The balance pill
        // takes its natural width as long as the ID and rank rows still fit
        // beside it; only the name gives way, with an ellipsis.
        final avatarSize = constraints.maxWidth < 320 ? 64.0 : 80.0;
        final rest = constraints.maxWidth - avatarSize - _PanelSpace.avatarGap - _PanelSpace.pillGap;
        final scaler = MediaQuery.textScalerOf(context);
        double textWidth(String text, TextStyle style) {
          final painter = TextPainter(
            text: TextSpan(text: text, style: style),
            textDirection: TextDirection.ltr,
            textScaler: scaler,
            maxLines: 1,
          )..layout();
          final w = painter.width;
          painter.dispose();
          return w;
        }

        var infoMin = 72.0;
        if (hasUid) infoMin = math.max(infoMin, _GameIdCopy.iconWidth + textWidth(codmUid, idStyle));
        if (hasRank) infoMin = math.max(infoMin, textWidth(scoreText, scoreStyle) + 8 + _rankBadgeSize);
        final pillMax = math.max(rest - infoMin, rest * 0.5);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: pillMax),
              child: BalancePill(amount: data.wallet.available, onTap: () => context.push('/deposit')),
            ),
            const SizedBox(width: _PanelSpace.pillGap),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  // Same height as the pill so the name and the balance
                  // share one centre line.
                  SizedBox(
                    height: BalancePill.height,
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Text(
                        name,
                        key: const ValueKey('home-game-name'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        softWrap: false,
                        // A Latin name reads left to right, so its ellipsis
                        // lands at its end rather than its start.
                        textDirection: _latinFirst.hasMatch(name) ? TextDirection.ltr : TextDirection.rtl,
                        style: KzText.headline.copyWith(height: 1.3),
                      ),
                    ),
                  ),
                  if (hasUid) _GameIdCopy(uid: codmUid, style: idStyle),
                  if (hasRank) ...[
                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(scoreText, maxLines: 1, style: scoreStyle),
                          ),
                        ),
                        const SizedBox(width: 8),
                        HomeRankBadge(tier: profile.rank!, size: _rankBadgeSize),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: _PanelSpace.avatarGap),
            GestureDetector(
              onTap: () => context.go('/profile'),
              child: FramedAvatar(avatarKey: profile.avatar, frameKey: profile.avatarFrame, size: avatarSize),
            ),
          ],
        );
      },
    );
  }
}

/// The player's game ID; tapping it copies the ID.
class _GameIdCopy extends StatelessWidget {
  const _GameIdCopy({required this.uid, required this.style});

  final String uid;
  final TextStyle style;

  /// Width of the copy icon and its gap.
  static const iconWidth = 18.0;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () async {
        await Clipboard.setData(ClipboardData(text: uid));
        if (context.mounted) context.showSuccess('شناسهٔ بازی کپی شد.');
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(KzIcons.copy, size: 14, color: KzColors.textMuted),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                uid,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.ltr,
                style: style,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The banner bubbles under the profile, evenly spaced. The row scrolls
/// edge to edge and rests aligned with the header's side padding.
class _BannerRow extends StatelessWidget {
  const _BannerRow({required this.banners});

  final List<HomeBanner> banners;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _BannerBubble.height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: _PanelSpace.side),
        itemCount: banners.length,
        separatorBuilder: (_, _) => const SizedBox(width: _PanelSpace.bannerGap),
        itemBuilder: (context, i) => _BannerBubble(banner: banners[i]),
      ),
    );
  }
}

/// The subtle stroke along the panel's bottom edge only; the top and sides
/// meet the screen edge with no line.
class _PanelEdgePainter extends CustomPainter {
  const _PanelEdgePainter();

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
  bool shouldRepaint(_PanelEdgePainter oldDelegate) => false;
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

  /// Height of the pill; the home name line matches it.
  static const height = 34.0;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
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

  /// Height of a bubble with its label.
  static const height = 80.0;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _open(context),
      child: SizedBox(
        width: 72,
        height: height,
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
