import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/persian.dart';
import '../../data/models/room.dart';
import '../../ui/icons.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/media.dart';

enum SlotTeamPalette { blue, red }

abstract final class SlotTeamStyle {
  static const designWidth = 339.0;
  static const designCell = 107.35;
  static const designShortRowCell = 114.0;
  static const designAvatar = 74.0;
  static const frame = Color(0xFF070C10);
  static const avatarStroke = Color(0xFFDCE0E2);
  static const pattern = AssetImage('assets/images/background/pattern.webp');

  static LinearGradient gradient(SlotTeamPalette palette) => switch (palette) {
    SlotTeamPalette.blue => const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xDB030A10), Color(0xBF1C526C)],
    ),
    SlotTeamPalette.red => const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xDB6A2934), Color(0xBF0B080B)],
    ),
  };

  static Color accent(SlotTeamPalette palette) => switch (palette) {
    SlotTeamPalette.blue => const Color(0xFF6DA6D4),
    SlotTeamPalette.red => const Color(0xFFEF7D8B),
  };

  static SlotTeamPalette paletteFor(int index) => index.isEven ? SlotTeamPalette.blue : SlotTeamPalette.red;
}

Set<int> reservedSeats(Slot slot) {
  if (slot.pendingInvitations <= 0) return const {};
  final free = slot.seats.where((s) => !s.occupied).map((s) => s.seatNumber).toList();
  return free.reversed.take(slot.pendingInvitations).toSet();
}

List<List<T>> balancedRows<T>(List<T> items, {int maxPerRow = 3}) {
  if (items.isEmpty) return const [];
  final rows = (items.length / maxPerRow).ceil();
  final perRow = (items.length / rows).ceil();
  return [for (var i = 0; i < items.length; i += perRow) items.sublist(i, math.min(i + perRow, items.length))];
}

class SlotTeamsView extends StatelessWidget {
  const SlotTeamsView({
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
    if (slots.slots.length <= 2) return 1;
    if (room.slotSize <= 1) return 3;
    if (room.slotSize == 2) return 2;
    return 1;
  }

  String _title(Slot slot) =>
      slot.teamName ??
      (room.isTeamFormat ? 'تیم ${Fa.digits(slot.slotNumber)}' : 'جایگاه ${Fa.digits(slot.slotNumber)}');

  Widget _panel(Slot slot, int index, {EdgeInsets? padding, bool compact = false, bool overlapDivider = false}) {
    return SlotTeamPanel(
      slot: slot,
      palette: SlotTeamStyle.paletteFor(index),
      title: _title(slot),
      tag: room.isTeamFormat ? 'TM | ${slot.slotNumber}' : null,
      myId: myId,
      locked: slots.movementLocked,
      compact: compact,
      padding: padding,
      showStatus: room.isTeamFormat,
      onSeat: (seat) => onSeat(slot, seat),
      onSitAsTeam: onSitAsTeam(slot),
      divider: overlapDivider ? const VersusDivider() : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = slots.slots;
    if (list.length == 2) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: ColoredBox(
          key: const ValueKey('slot-teams-versus'),
          color: SlotTeamStyle.frame,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _panel(list[0], 0, padding: const EdgeInsets.fromLTRB(12, 12, 12, 44)),
              _panel(list[1], 1, padding: const EdgeInsets.fromLTRB(12, 36, 12, 20), overlapDivider: true),
            ],
          ),
        ),
      );
    }
    final columns = _columns;
    final rows = <List<int>>[
      for (var i = 0; i < list.length; i += columns) [for (var j = i; j < math.min(i + columns, list.length); j++) j],
    ];
    return Padding(
      key: const ValueKey('slot-teams-grid'),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var k = 0; k < columns; k++) ...[
                    if (k > 0) const SizedBox(width: 10),
                    Expanded(
                      child: k < row.length
                          ? _panel(
                              list[row[k]],
                              columns == 2 ? row[k] ~/ 2 + k : row[k],
                              compact: columns > 1,
                              padding: columns > 1
                                  ? const EdgeInsets.fromLTRB(6, 10, 6, 12)
                                  : const EdgeInsets.fromLTRB(12, 12, 12, 16),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class SlotTeamPanel extends StatelessWidget {
  const SlotTeamPanel({
    super.key,
    required this.slot,
    required this.palette,
    required this.title,
    required this.myId,
    required this.locked,
    required this.onSeat,
    this.tag,
    this.onSitAsTeam,
    this.compact = false,
    this.showStatus = true,
    this.padding,
    this.divider,
  });

  final Slot slot;
  final SlotTeamPalette palette;
  final String title;
  final String? tag;
  final String? myId;
  final bool locked;
  final bool compact;
  final bool showStatus;
  final EdgeInsets? padding;
  final Widget? divider;
  final ValueChanged<Seat> onSeat;
  final VoidCallback? onSitAsTeam;

  @override
  Widget build(BuildContext context) {
    final mine = slot.hasPlayer(myId);
    final reserved = reservedSeats(slot);
    final accent = SlotTeamStyle.accent(palette);
    final content = Padding(
      padding: padding ?? const EdgeInsets.fromLTRB(12, 12, 12, 16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final rows = balancedRows(slot.seats);
          final perRow = rows.isEmpty ? 1 : rows.first.length;
          final scale = math.min(1.0, width / (SlotTeamStyle.designWidth - 24));
          final cell = math.min(SlotTeamStyle.designCell * scale, width / perRow);
          final avatar = cell * SlotTeamStyle.designAvatar / SlotTeamStyle.designCell;
          final label = (12 * cell / SlotTeamStyle.designCell).clamp(10.0, 12.0);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(width: 3, height: 12, decoration: BoxDecoration(color: mine ? KzColors.blueSky : accent)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: KzText.small.copyWith(color: KzColors.text, fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (tag != null && !compact)
                    Text(
                      tag!,
                      textDirection: TextDirection.ltr,
                      style: KzText.latinMono.copyWith(fontSize: 10, color: const Color(0xB3FFFFFF)),
                    ),
                ],
              ),
              SizedBox(height: compact ? 10 : 20 * scale),
              for (var r = 0; r < rows.length; r++) ...[
                if (r > 0) SizedBox(height: 17.8 * cell / SlotTeamStyle.designCell),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final seat in rows[r])
                      SizedBox(
                        width: rows[r].length < perRow
                            ? math.min(
                                cell * SlotTeamStyle.designShortRowCell / SlotTeamStyle.designCell,
                                width / rows[r].length,
                              )
                            : cell,
                        child: SlotSeat(
                          seat: seat,
                          size: avatar,
                          labelSize: label,
                          isMe: seat.player?.id == myId,
                          reserved: reserved.contains(seat.seatNumber),
                          tappable: !seat.occupied && !locked && !reserved.contains(seat.seatNumber),
                          onTap: () => onSeat(seat),
                        ),
                      ),
                  ],
                ),
              ],
              if (onSitAsTeam != null || showStatus) ...[
                const SizedBox(height: 14),
                SizedBox(
                  height: 34,
                  child: onSitAsTeam != null
                      ? KzButton(
                          label: 'نشستن تیمی',
                          icon: KzIcons.teamUp,
                          size: KzButtonSize.small,
                          variant: KzButtonVariant.glass,
                          onPressed: onSitAsTeam,
                        )
                      : Center(
                          child: Text(
                            slot.isFull ? 'تیم کامل' : '${Fa.digits(slot.freeCount)} جای خالی',
                            style: KzText.caption.copyWith(
                              color: slot.isFull ? KzColors.mint : const Color(0xCCFFFFFF),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                ),
              ],
            ],
          );
        },
      ),
    );
    final body = DecoratedBox(
      decoration: const BoxDecoration(
        color: SlotTeamStyle.frame,
        image: DecorationImage(image: SlotTeamStyle.pattern, fit: BoxFit.cover),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: SlotTeamStyle.gradient(palette)),
        child: content,
      ),
    );
    final panel = Semantics(
      container: true,
      label: title,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(border: mine ? Border.all(color: KzColors.blueSky, width: 1.5) : null),
        child: body,
      ),
    );
    if (divider == null) return panel;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        panel,
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: FractionalTranslation(translation: const Offset(0, -0.4875), child: divider),
        ),
      ],
    );
  }
}

class SlotSeat extends StatelessWidget {
  const SlotSeat({
    super.key,
    required this.seat,
    required this.isMe,
    required this.tappable,
    required this.onTap,
    this.reserved = false,
    this.size = SlotTeamStyle.designAvatar,
    this.labelSize = 12,
  });

  final Seat seat;
  final bool isMe;
  final bool reserved;
  final bool tappable;
  final VoidCallback onTap;
  final double size;
  final double labelSize;

  Widget _label(String text, Color color) => Padding(
    padding: EdgeInsets.only(top: size * 8 / SlotTeamStyle.designAvatar),
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: KzText.body.copyWith(fontSize: labelSize, height: 17 / 12, fontWeight: FontWeight.w400, color: color),
    ),
  );

  Widget _square({required Color border, required Color fill, required Widget child, double width = 1}) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: fill,
      border: Border.all(color: border, width: width),
    ),
    alignment: Alignment.center,
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final player = seat.player;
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
              Container(
                width: size,
                height: size,
                foregroundDecoration: BoxDecoration(
                  border: Border.all(color: isMe ? KzColors.blueSky : SlotTeamStyle.avatarStroke, width: isMe ? 2 : 1),
                ),
                child: Image.asset(
                  AvatarArt.assetFor(player.avatar),
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                  cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
                ),
              ),
              _label(player.displayName, isMe ? KzColors.blueSky : Colors.white),
            ],
          ),
        ),
      );
    }
    if (reserved) {
      return Semantics(
        label: 'صندلی رزروشده برای دعوت ${seat.seatNumber}',
        excludeSemantics: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _square(
              border: const Color(0xB3FFB020),
              fill: const Color(0x26FFB020),
              child: Icon(KzIcons.hourglass, size: size * 0.36, color: KzColors.amber),
            ),
            _label('رزرو', KzColors.amber),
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
            _square(
              border: tappable ? const Color(0x99DCE0E2) : const Color(0x40DCE0E2),
              fill: const Color(0x1AFFFFFF),
              child: Icon(KzIcons.plus, size: size * 0.36, color: tappable ? Colors.white : KzColors.textFaint),
            ),
            _label('خالی', tappable ? const Color(0xCCFFFFFF) : KzColors.textFaint),
          ],
        ),
      ),
    );
  }
}

class VersusDivider extends StatelessWidget {
  const VersusDivider({super.key, this.label = 'VS'});

  final String label;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final scale = width / SlotTeamStyle.designWidth;
        return ExcludeSemantics(
          child: SizedBox(
            width: width,
            height: 50.22 * scale,
            child: CustomPaint(
              painter: _VersusPainter(),
              child: Padding(
                padding: EdgeInsets.only(top: 13.3 * scale),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Text(
                    label,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                      fontFamily: kzFont,
                      fontSize: 19 * scale,
                      height: 24 / 19,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _VersusPainter extends CustomPainter {
  static Path _poly(List<double> xy) {
    final path = Path()..moveTo(xy[0], xy[1]);
    for (var i = 2; i < xy.length; i += 2) {
      path.lineTo(xy[i], xy[i + 1]);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / SlotTeamStyle.designWidth;
    canvas.save();
    canvas.scale(s);
    canvas.drawLine(
      const Offset(0, 24.48),
      const Offset(SlotTeamStyle.designWidth, 24.48),
      Paint()
        ..color = const Color(0xFF02080B)
        ..strokeWidth = 5,
    );
    canvas.drawPath(
      _poly([69.06, 18.2, 139.99, 18.2, 149.41, 3.14, 155.69, 3.14, 143.13, 25.11, 67.8, 25.11]),
      Paint()..color = const Color(0xFF4B8FC5),
    );
    canvas.drawPath(
      _poly([72.19, 19.46, 134.35, 19.46, 131.83, 21.97, 70.94, 21.97]),
      Paint()..color = const Color(0xFF6DA6D4),
    );
    final notch = Paint()
      ..color = const Color(0xFF1E4564)
      ..strokeWidth = 1.5;
    canvas
      ..drawLine(const Offset(91.66, 21.34), const Offset(94.17, 21.34), notch)
      ..drawLine(const Offset(110.49, 21.34), const Offset(113.63, 21.34), notch)
      ..drawLine(const Offset(114.88, 21.34), const Offset(118.02, 21.34), notch);
    canvas.drawPath(
      _poly([188.33, 26.37, 270.57, 26.37, 268.06, 33.9, 197.12, 33.9, 190.22, 45.83, 181.43, 45.83]),
      Paint()..color = const Color(0xFFC85A6B),
    );
    canvas.drawPath(
      _poly([197.75, 28.25, 267.43, 28.25, 265.55, 30.76, 195.87, 30.76]),
      Paint()..color = const Color(0xFFEF7D8B),
    );
    canvas.drawPath(
      _poly([155.69, 0, 182.06, 0, 196.49, 24.48, 182.06, 48.96, 155.69, 48.96, 141.88, 24.48]),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0C202B), Color(0xFF0B1419), Color(0xFF35191E)],
        ).createShader(const Rect.fromLTWH(141.88, 0, 54.62, 48.96)),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _VersusPainter oldDelegate) => false;
}
