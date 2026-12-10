import 'package:material_ui/material_ui.dart';

import '../../core/format/persian.dart';
import '../../data/models/room.dart';
import '../theme.dart';
import 'buttons.dart';
import 'chips.dart';
import 'glass.dart';
import 'media.dart';
import '../icons.dart';

Color roomStatusColor(String status) => switch (status) {
  'open' => KzColors.mint,
  'full' => KzColors.amber,
  'locked' => KzColors.blueSky,
  'live' => KzColors.redLight,
  'cancelled' => KzColors.red,
  _ => KzColors.textMuted,
};

String roomTagline(Room room) {
  final format = room.teamFormat.toUpperCase();
  final game = room.gameType == 'multiplayer' ? 'MULTIPLAYER' : 'BATTLE ROYALE';
  return 'KZ${room.code} | $format | $game';
}

String roomSchedule(Room room) {
  final at = room.startAt;
  if (at == null) return room.startMode == 'manual' ? 'زمان شروع توسط مدیر اعلام می‌شود' : '—';
  return '${Fa.weekday(at)} ساعت ${Fa.time(at)} · ${Fa.date(at)}';
}

class RoomBanner extends StatelessWidget {
  const RoomBanner({super.key, required this.room, this.height = 120, this.titleSize = 17});

  final Room room;
  final double height;
  final double titleSize;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ServerImage(
            fileId: room.imageFileId,
            fallbackAsset: RoomArt.assetFor(gameType: room.gameType, teamFormat: room.teamFormat),
          ),
          const DecoratedBox(decoration: BoxDecoration(gradient: KzColors.shadeGradient)),
          PositionedDirectional(
            top: 10,
            start: 10,
            child: _GamePill(text: '${room.gameTypeLabel} · ${room.teamFormatLabel}'),
          ),
          PositionedDirectional(
            top: 10,
            end: 10,
            child: StatusPill(label: room.statusLabel, color: roomStatusColor(room.status)),
          ),
          PositionedDirectional(
            bottom: 10,
            start: 14,
            end: 110,
            child: Text(
              room.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: KzText.headline.copyWith(fontSize: titleSize, fontWeight: FontWeight.w800),
            ),
          ),
          PositionedDirectional(
            bottom: 14,
            end: 14,
            child: Text(
              '${Fa.digits(room.freeSeats)} نفر باقی مانده',
              style: KzText.caption.copyWith(color: KzColors.text),
            ),
          ),
        ],
      ),
    );
  }
}

class _GamePill extends StatelessWidget {
  const _GamePill({required this.text});

  final String text;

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
          const Icon(KzIcons.crosshair, size: 12, color: KzColors.blueSky),
          const SizedBox(width: 5),
          Text(text, style: KzText.caption.copyWith(color: KzColors.text, height: 1.2)),
        ],
      ),
    );
  }
}

class MoneyTile extends StatelessWidget {
  const MoneyTile({super.key, required this.icon, required this.caption, required this.value, this.gold = false});

  final IconData icon;
  final String caption;
  final String value;
  final bool gold;

  @override
  Widget build(BuildContext context) {
    final color = gold ? KzColors.gold : KzColors.text;
    return Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        gradient: KzColors.glassGradient,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: KzColors.edge, width: 0.75),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KzText.caption.copyWith(fontSize: 9.5, height: 1.3),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KzText.body.copyWith(color: color, fontWeight: FontWeight.w800, height: 1.3),
                ),
              ],
            ),
          ),
          Icon(icon, size: 18, color: gold ? KzColors.gold : KzColors.textMuted),
        ],
      ),
    );
  }
}

class RoomCard extends StatelessWidget {
  const RoomCard({super.key, required this.room, required this.onOpen});

  final Room room;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final winners = room.projection.rows.length;
    return Semantics(
      button: true,
      label: room.displayName,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(KzRadius.card),
              child: SizedBox(
                height: 150,
                child: ServerImage(
                  fileId: room.imageFileId,
                  fallbackAsset: RoomArt.assetFor(gameType: room.gameType, teamFormat: room.teamFormat),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    room.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KzText.headline.copyWith(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 8),
                StatusPill(label: room.statusLabel, color: roomStatusColor(room.status)),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(KzIcons.crosshair, size: 14, color: KzColors.blueSky),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${room.gameTypeLabel} · ${room.teamFormatLabel}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KzText.small.copyWith(color: KzColors.text),
                  ),
                ),
                Text('${Fa.digits(room.freeSeats)} نفر باقی مانده', style: KzText.caption),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              roomTagline(room),
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.right,
              style: KzText.latinMono.copyWith(color: KzColors.textMuted),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(KzIcons.calendar, size: 14, color: KzColors.textMuted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(roomSchedule(room), style: KzText.small.copyWith(color: KzColors.text)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: MoneyTile(
                    icon: KzIcons.trophy,
                    gold: true,
                    caption: winners > 0
                        ? 'جایزه · برای ${Fa.digits(winners)} نفر'
                        : (room.hasPrize ? room.payoutModelLabel : 'جایزه'),
                    value: room.hasPrize ? Fa.toman(room.prizePool) : 'بدون جایزه',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: MoneyTile(
                    icon: KzIcons.ticket,
                    caption: 'هزینهٔ ورود',
                    value: room.isFree ? 'رایگان' : Fa.toman(room.entryFee),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text('ظرفیت', style: KzText.caption),
                const Spacer(),
                Text(
                  '${Fa.digits(room.registeredCount)}/${Fa.digits(room.playerCapacity)}',
                  style: KzText.caption.copyWith(color: KzColors.text, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 6),
            CapacityBar(value: room.fillRatio),
            const SizedBox(height: 12),
            KzButton(
              label: room.isRegistered ? 'ورود به روم' : (room.isOpen ? 'عضویت' : 'مشاهده'),
              size: KzButtonSize.small,
              variant: room.isRegistered ? KzButtonVariant.success : KzButtonVariant.primary,
              onPressed: onOpen,
            ),
          ],
        ),
      ),
    );
  }
}

class RoomMiniCard extends StatelessWidget {
  const RoomMiniCard({super.key, required this.room, required this.onOpen});

  final Room room;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 150,
      child: Align(
        alignment: Alignment.topCenter,
        child: Semantics(
          button: true,
          label: room.displayName,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onOpen,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SizedBox(
                    height: 64,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ServerImage(
                          fileId: room.imageFileId,
                          fallbackAsset: RoomArt.assetFor(gameType: room.gameType, teamFormat: room.teamFormat),
                        ),
                        const DecoratedBox(decoration: BoxDecoration(gradient: KzColors.shadeGradient)),
                        PositionedDirectional(
                          bottom: 4,
                          start: 8,
                          end: 8,
                          child: Text(
                            room.gameTypeLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: KzText.bodyStrong.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                GlassCard(
                  padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
                  radius: 16,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        room.teamFormat.toUpperCase(),
                        textAlign: TextAlign.center,
                        textDirection: TextDirection.ltr,
                        style: KzText.latinMono.copyWith(fontSize: 9.5, color: KzColors.textMuted),
                      ),
                      const SizedBox(height: 4),
                      _MiniLine(
                        text: room.startAt == null
                            ? 'زمان اعلام می‌شود'
                            : '${Fa.weekday(room.startAt)} ${Fa.time(room.startAt)}',
                      ),
                      const SizedBox(height: 4),
                      _MiniLine(text: room.isFree ? 'رایگان' : Fa.toman(room.entryFee)),
                      const SizedBox(height: 4),
                      _MiniLine(
                        text: room.hasPrize ? Fa.toman(room.prizePool) : room.payoutModelLabel,
                        gold: room.hasPrize,
                      ),
                      const SizedBox(height: 6),
                      KzButton(
                        label: room.isRegistered ? 'ورود به روم' : 'مشاهده',
                        size: KzButtonSize.small,
                        variant: room.isRegistered ? KzButtonVariant.success : KzButtonVariant.primary,
                        onPressed: onOpen,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniLine extends StatelessWidget {
  const _MiniLine({required this.text, this.gold = false});

  final String text;
  final bool gold;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(12)),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: KzText.caption.copyWith(color: gold ? KzColors.gold : KzColors.text, fontSize: 9.5, height: 1.2),
      ),
    );
  }
}
