import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/persian.dart';
import '../../data/models/room.dart';
import '../../ui/icons.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/media.dart';
import 'slot_teams_view.dart';

abstract final class BrSlotStyle {
  static const designCard = 179.0;
  static const card = Color(0x2E2B2B2B);
  static const radius = 6.0;
  static const goldFrame = 'assets/images/avatars/frame.webp';
  static const blueFrame = 'assets/images/avatars/frame_blue.webp';
  static const emptySeat = 'assets/images/avatars/seat_empty.webp';
}

class BrSlotGrid extends StatelessWidget {
  const BrSlotGrid({
    super.key,
    required this.room,
    required this.slots,
    required this.myId,
    required this.onSeat,
    required this.onSitAsTeam,
  });

  final Room room;
  final RoomSlots slots;
  final String? myId;
  final void Function(Slot slot, Seat seat) onSeat;
  final VoidCallback? Function(Slot slot) onSitAsTeam;

  int get _columns {
    if (room.slotSize <= 1) return 4;
    if (room.slotSize <= 4) return 2;
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    final list = slots.slots;
    final columns = _columns;
    return Padding(
      key: const ValueKey('br-slot-grid'),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          const gap = 6.0;
          final cardWidth = (constraints.maxWidth - gap * (columns - 1)) / columns;
          final scale = ((constraints.maxWidth - gap) / 2 / BrSlotStyle.designCard).clamp(0.6, 1.25);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < list.length; i += columns)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var k = 0; k < columns; k++) ...[
                        if (k > 0) const SizedBox(width: gap),
                        SizedBox(
                          width: cardWidth,
                          child: i + k < list.length
                              ? BrSlotCard(
                                  slot: list[i + k],
                                  scale: scale,
                                  width: cardWidth,
                                  myId: myId,
                                  locked: slots.movementLocked,
                                  showStatus: room.isTeamFormat,
                                  onSeat: (seat) => onSeat(list[i + k], seat),
                                  onSitAsTeam: onSitAsTeam(list[i + k]),
                                )
                              : null,
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class BrSlotCard extends StatelessWidget {
  const BrSlotCard({
    super.key,
    required this.slot,
    required this.scale,
    required this.width,
    required this.myId,
    required this.locked,
    required this.onSeat,
    this.onSitAsTeam,
    this.showStatus = true,
  });

  final Slot slot;
  final double scale;
  final double width;
  final String? myId;
  final bool locked;
  final bool showStatus;
  final ValueChanged<Seat> onSeat;
  final VoidCallback? onSitAsTeam;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final mine = slot.hasPlayer(myId);
    final reserved = reservedSeats(slot);
    final seatWidth = math.min(43.7 * s, (width - 18 * s) / math.max(1, slot.seats.length));
    final tagSize = math.max(7 * s, 10.0);
    final nameSize = math.max(5 * s, 8.0);
    final labelRow = math.max(17 * s, tagSize * 1.6);
    final tagStyle = KzText.latinMono.copyWith(
      fontSize: tagSize,
      height: 1.2,
      fontWeight: FontWeight.w400,
      letterSpacing: -0.24,
      color: Colors.white,
    );
    final trailing = onSitAsTeam != null
        ? _SitAsTeamPill(onPressed: onSitAsTeam!, fontSize: math.max(6 * s, 9.0))
        : showStatus
        ? Text(
            slot.isFull ? 'تیم کامل' : '${Fa.digits(slot.freeCount)} جای خالی',
            style: KzText.caption.copyWith(
              fontSize: math.max(6 * s, 9.0),
              height: 1.2,
              color: slot.isFull ? KzColors.mint : const Color(0xB3FFFFFF),
              fontWeight: FontWeight.w600,
            ),
          )
        : null;
    return Semantics(
      container: true,
      label: 'تیم ${Fa.digits(slot.slotNumber)}',
      child: Stack(
        children: [
          Positioned.fill(
            top: 2.9 * s,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: BrSlotStyle.card,
                borderRadius: BorderRadius.circular(BrSlotStyle.radius * s),
                border: mine ? Border.all(color: const Color(0x803D8BFF)) : null,
              ),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: labelRow,
                child: Padding(
                  padding: EdgeInsetsDirectional.only(start: 4.9 * s, end: 4 * s),
                  child: Row(
                    children: [
                      Text('TM | ${slot.slotNumber}', textDirection: TextDirection.ltr, style: tagStyle),
                      const Spacer(),
                      ?trailing,
                    ],
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(9 * s, 0, 9 * s, 6 * s),
                child: Row(
                  mainAxisAlignment: slot.seats.length >= 4
                      ? MainAxisAlignment.spaceBetween
                      : MainAxisAlignment.spaceEvenly,
                  children: [
                    for (final seat in slot.seats)
                      BrSeat(
                        seat: seat,
                        scale: s,
                        width: seatWidth,
                        nameSize: nameSize,
                        isMe: seat.player?.id == myId,
                        reserved: reserved.contains(seat.seatNumber),
                        tappable: !seat.occupied && !locked && !reserved.contains(seat.seatNumber),
                        onTap: () => onSeat(seat),
                      ),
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

class _SitAsTeamPill extends StatelessWidget {
  const _SitAsTeamPill({required this.onPressed, required this.fontSize});

  final VoidCallback onPressed;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: const Color(0x1F3D8BFF),
            border: Border.all(color: const Color(0x803D8BFF), width: 0.75),
            borderRadius: BorderRadius.circular(KzRadius.pill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(KzIcons.teamUp, size: fontSize + 2, color: KzColors.link),
              const SizedBox(width: 3),
              Text('نشستن تیمی', style: KzText.buttonSmall.copyWith(fontSize: fontSize, height: 1.3)),
            ],
          ),
        ),
      ),
    );
  }
}

class BrSeat extends StatelessWidget {
  const BrSeat({
    super.key,
    required this.seat,
    required this.scale,
    required this.width,
    required this.nameSize,
    required this.isMe,
    required this.tappable,
    required this.onTap,
    this.reserved = false,
  });

  final Seat seat;
  final double scale;
  final double width;
  final double nameSize;
  final bool isMe;
  final bool reserved;
  final bool tappable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final box = Size(30 * s, 29.7 * s);
    final player = seat.player;
    final dpr = MediaQuery.devicePixelRatioOf(context);

    Widget name(String text, Color color) => SizedBox(
      width: width,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: KzText.latinMono.copyWith(
          fontSize: nameSize,
          height: 1.5,
          fontWeight: FontWeight.w400,
          letterSpacing: -0.24,
          color: color,
        ),
      ),
    );

    if (seat.occupied && player != null) {
      return Semantics(
        button: true,
        label: player.displayName,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: () => context.push('/player/${player.id}'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.fromSize(
                size: box,
                child: Stack(
                  children: [
                    Positioned(
                      left: 4.6 * s,
                      top: 4.6 * s,
                      width: 20.9 * s,
                      height: 21.4 * s,
                      child: DecoratedBox(
                        position: DecorationPosition.foreground,
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment(0, -0.45),
                            colors: [Color(0x40000000), Color(0x00000000)],
                          ),
                        ),
                        child: Image.asset(
                          AvatarArt.assetFor(player.avatar),
                          fit: BoxFit.cover,
                          cacheWidth: (21 * s * dpr).round(),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: Image.asset(
                        isMe ? BrSlotStyle.blueFrame : BrSlotStyle.goldFrame,
                        fit: BoxFit.fill,
                        cacheWidth: (30 * s * dpr).round(),
                      ),
                    ),
                  ],
                ),
              ),
              name(player.displayName, isMe ? KzColors.blueSky : Colors.white),
            ],
          ),
        ),
      );
    }

    final bracket = Image.asset(
      BrSlotStyle.emptySeat,
      width: 29 * s,
      height: 29 * s,
      fit: BoxFit.fill,
      color: reserved ? KzColors.amber : (tappable ? null : const Color(0x66FFFFFF)),
      colorBlendMode: BlendMode.modulate,
    );
    if (reserved) {
      return Semantics(
        label: 'صندلی رزروشده برای دعوت ${seat.seatNumber}',
        excludeSemantics: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.fromSize(
              size: box,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  bracket,
                  Icon(KzIcons.hourglass, size: 11 * s, color: KzColors.amber),
                ],
              ),
            ),
            name('رزرو', KzColors.amber),
          ],
        ),
      );
    }
    return Semantics(
      button: tappable,
      label: 'صندلی خالی ${seat.seatNumber}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: tappable ? onTap : null,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.fromSize(
              size: box,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  bracket,
                  if (tappable) Icon(KzIcons.plus, size: 9 * s, color: const Color(0x80FFFFFF)),
                ],
              ),
            ),
            name('', Colors.white),
          ],
        ),
      ),
    );
  }
}
