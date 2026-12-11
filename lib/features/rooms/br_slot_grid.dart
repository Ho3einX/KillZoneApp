import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/persian.dart';
import '../../data/models/room.dart';
import '../../data/models/user.dart';
import '../../ui/icons.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/media.dart';

abstract final class BrSlotStyle {
  static const designCard = 179.0;
  static const card = Color(0x2E2B2B2B);
  static const mineCard = Color(0x47464C55);
  static const plainStroke = Color(0xFFDCE0E2);
  static const radius = 6.0;
  static const myFrame = 'assets/images/avatars/frame_blue.webp';
  static const emptySeat = 'assets/images/avatars/seat_empty.webp';
}

class BrSlotGrid extends StatelessWidget {
  const BrSlotGrid({super.key, required this.room, required this.slots, required this.myId, required this.onSeat});

  final Room room;
  final RoomSlots slots;
  final String? myId;
  final void Function(Slot slot, Seat seat) onSeat;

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
                                  onSeat: (seat) => onSeat(list[i + k], seat),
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
  });

  final Slot slot;
  final double scale;
  final double width;
  final String? myId;
  final bool locked;
  final ValueChanged<Seat> onSeat;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final mine = slot.hasPlayer(myId);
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
    return Semantics(
      container: true,
      label: 'تیم ${Fa.digits(slot.slotNumber)}',
      child: Stack(
        children: [
          Positioned.fill(
            top: 2.9 * s,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: mine ? BrSlotStyle.mineCard : BrSlotStyle.card,
                borderRadius: BorderRadius.circular(BrSlotStyle.radius * s),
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
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text('تیم | ${slot.slotNumber}', textDirection: TextDirection.ltr, style: tagStyle),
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
                        tappable: !seat.occupied && !locked,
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
  });

  final Seat seat;
  final double scale;
  final double width;
  final double nameSize;
  final bool isMe;
  final bool tappable;
  final VoidCallback onTap;

  Widget _framed(UserSummary player, double s, double dpr) => Stack(
    key: const ValueKey('br-seat-framed'),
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
          child: Image.asset(AvatarArt.assetFor(player.avatar), fit: BoxFit.cover, cacheWidth: (21 * s * dpr).round()),
        ),
      ),
      Positioned.fill(
        child: Image.asset(BrSlotStyle.myFrame, fit: BoxFit.fill, cacheWidth: (30 * s * dpr).round()),
      ),
    ],
  );

  Widget _plain(UserSummary player, double s, double dpr) => Center(
    key: const ValueKey('br-seat-plain'),
    child: Container(
      width: 24 * s,
      height: 24 * s,
      foregroundDecoration: BoxDecoration(border: Border.all(color: BrSlotStyle.plainStroke, width: 0.75)),
      child: Image.asset(
        AvatarArt.assetFor(player.avatar),
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
        cacheWidth: (24 * s * dpr).round(),
      ),
    ),
  );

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
              SizedBox.fromSize(size: box, child: isMe ? _framed(player, s, dpr) : _plain(player, s, dpr)),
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
      color: tappable ? null : const Color(0x66FFFFFF),
      colorBlendMode: BlendMode.modulate,
    );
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
