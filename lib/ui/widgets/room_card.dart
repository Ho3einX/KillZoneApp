import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/format/persian.dart';
import '../../data/models/room.dart';
import '../theme.dart';
import 'buttons.dart';
import 'chips.dart';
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

/// `KZ60 | SQUAD | BATTLE ROYALE`; [withFormat] false drops the team format where an icon already shows it.
String roomTagline(Room room, {bool withFormat = true}) {
  final format = room.teamFormat.toUpperCase();
  final game = room.gameType == 'multiplayer' ? 'MULTIPLAYER' : 'BATTLE ROYALE';
  return withFormat ? 'KZ${room.code} | $format | $game' : 'KZ${room.code} | $game';
}

String roomSchedule(Room room) {
  final at = room.startAt;
  if (at == null) return room.startMode == 'manual' ? 'زمان شروع توسط مدیر اعلام می‌شود' : '—';
  return '${Fa.weekday(at)} ساعت ${Fa.time(at)} · ${Fa.date(at)}';
}

/// Room Details header: the [RoomMiniCard] look scaled up. The art carries the game, status, name and a
/// team-format icon chip, and stretches blurred into the glass [panel] below it.
class RoomDetailHeader extends StatelessWidget {
  const RoomDetailHeader({super.key, required this.room, required this.panel});

  final Room room;
  final Widget panel;

  static const double imageHeight = 144;
  static const double radius = KzRadius.hero;

  // Scaled from the mini card by imageHeight (64 -> 144, x2.25).
  static const double bleedHeight = 54;
  static const double seamHeight = 22;
  static const double sourceRows = 20;
  static const double chipSize = 40;
  static const double iconSize = 25;

  static const _shade = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: [0.3, 1],
    colors: [Color(0x00000000), Color(0xA6000000)],
  );

  @override
  Widget build(BuildContext context) {
    final format = KzTeamFormat.parse(room.teamFormat);
    return RoomStretchCard(
      room: room,
      imageKey: const ValueKey('room-detail-image'),
      panelKey: const ValueKey('room-detail-info'),
      imageHeight: imageHeight,
      radius: radius,
      bleedHeight: bleedHeight,
      seamHeight: seamHeight,
      sourceRows: sourceRows,
      blurScale: 2,
      shade: _shade,
      panelPadding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      overlays: [
        PositionedDirectional(top: 12, start: 12, child: _GamePill(text: room.gameTypeLabel)),
        PositionedDirectional(
          top: 12,
          end: 12,
          child: StatusPill(label: room.statusLabel, color: roomStatusColor(room.status)),
        ),
        PositionedDirectional(
          bottom: 14,
          start: 14,
          end: format == null ? 14 : 14 + chipSize + 10,
          child: Text(
            room.displayName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KzText.headline.copyWith(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              shadows: const [Shadow(color: Color(0x99000000), blurRadius: 8)],
            ),
          ),
        ),
        if (format != null)
          PositionedDirectional(
            bottom: 10,
            end: 12,
            child: RoomFormatChip(format: format, label: roomTeamFormatName(room), size: chipSize, iconSize: iconSize),
          ),
      ],
      panel: panel,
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

/// Persian name of a room's team format; prefers the API's `team_format_label`.
String roomTeamFormatName(Room room) {
  if (room.teamFormatLabel.trim().isNotEmpty) return room.teamFormatLabel;
  return switch (KzTeamFormat.parse(room.teamFormat)) {
    KzTeamFormat.solo => 'انفرادی',
    KzTeamFormat.duo => 'دونفره',
    KzTeamFormat.squad => 'اسکواد',
    null => room.teamFormat,
  };
}

class RoomMiniCard extends StatelessWidget {
  const RoomMiniCard({super.key, required this.room, required this.onOpen});

  final Room room;
  final VoidCallback onOpen;

  static const double imageHeight = 64;
  static const double radius = 16;

  /// Height of the zone where the image's bottom edge stretches into the info panel.
  static const double bleedHeight = 24;

  /// Height of the image's bottom band where the blur fades in ahead of the bleed.
  static const double seamHeight = 10;

  @override
  Widget build(BuildContext context) {
    final format = KzTeamFormat.parse(room.teamFormat);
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
            child: RoomStretchCard(
              room: room,
              imageKey: const ValueKey('room-mini-image'),
              panelKey: const ValueKey('room-mini-info'),
              imageHeight: imageHeight,
              radius: radius,
              bleedHeight: bleedHeight,
              seamHeight: seamHeight,
              sourceRows: 9,
              panelPadding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
              overlays: [
                PositionedDirectional(
                  bottom: 4,
                  start: 8,
                  end: format == null ? 8 : 36,
                  child: Text(
                    room.gameTypeLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KzText.bodyStrong.copyWith(
                      fontWeight: FontWeight.w800,
                      shadows: const [Shadow(color: Color(0x99000000), blurRadius: 6)],
                    ),
                  ),
                ),
                // Sits on the image's lower band so it reads on art with a transparent pop-out top.
                if (format != null)
                  PositionedDirectional(
                    bottom: 6,
                    end: 6,
                    child: RoomFormatChip(format: format, label: roomTeamFormatName(room)),
                  ),
              ],
              panel: _MiniInfo(room: room, onOpen: onOpen),
            ),
          ),
        ),
      ),
    );
  }
}

/// Default shade over room art on the stretched cards: clear at the top, darkening toward the bottom edge.
const roomArtShade = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  stops: [0.3, 1],
  colors: [Color(0x00000000), Color(0x80000000)],
);

/// A room card made of the room's art on top (top-only radius, square bottom) and a glass info panel below it
/// (no top radius, no top border). The art's bottom rows are mirrored, stretched and blurred into the top
/// [bleedHeight] of the panel so the image appears to pour into the glass.
///
/// Shared by [RoomMiniCard] and the Room Details header; the geometry parameters scale it up for larger headers.
class RoomStretchCard extends StatelessWidget {
  const RoomStretchCard({
    super.key,
    required this.room,
    required this.panel,
    required this.imageHeight,
    required this.radius,
    required this.bleedHeight,
    required this.seamHeight,
    required this.sourceRows,
    this.blurScale = 1,
    this.shade = roomArtShade,
    this.overlays = const [],
    this.panelPadding = EdgeInsets.zero,
    this.imageKey,
    this.panelKey,
  });

  final Room room;

  /// Content of the glass info panel, laid over the stretched bleed.
  final Widget panel;

  /// Widgets positioned over the image (a [Stack] child list).
  final List<Widget> overlays;

  final double imageHeight;
  final double radius;

  /// Height of the zone where the image's bottom edge stretches into the info panel.
  final double bleedHeight;

  /// Height of the image's bottom band where the blur fades in ahead of the bleed.
  final double seamHeight;

  /// How many of the image's bottom rows are stretched over [bleedHeight].
  final double sourceRows;

  /// Multiplier on the seam/bleed blur radius.
  final double blurScale;

  final Gradient shade;
  final EdgeInsetsGeometry panelPadding;
  final Key? imageKey;
  final Key? panelKey;

  Widget _art() => Stack(
    fit: StackFit.expand,
    children: [
      ServerImage(
        fileId: room.imageFileId,
        fallbackAsset: RoomArt.assetFor(gameType: room.gameType, teamFormat: room.teamFormat),
      ),
      DecoratedBox(decoration: BoxDecoration(gradient: shade)),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final blur = blurScale == 1 ? _bleedBlur : _blur(blurScale);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 18, offset: Offset(0, 8))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            key: imageKey,
            borderRadius: BorderRadius.vertical(top: Radius.circular(radius)),
            child: SizedBox(
              height: imageHeight,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _art(),
                  // Blur ramps in over the image's last rows so the sharp art meets the stretched bleed
                  // below without a seam.
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: seamHeight,
                    child: _SeamBlur(imageHeight: imageHeight, filter: blur, child: _art()),
                  ),
                  ...overlays,
                ],
              ),
            ),
          ),
          CustomPaint(
            key: panelKey,
            foregroundPainter: _OpenTopEdgePainter(radius: radius, fadeIn: bleedHeight),
            child: ClipRRect(
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(radius)),
              child: DecoratedBox(
                decoration: const BoxDecoration(gradient: KzColors.glassGradient),
                child: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      height: bleedHeight,
                      child: _ImageBleed(imageHeight: imageHeight, sourceRows: sourceRows, filter: blur, child: _art()),
                    ),
                    Padding(padding: panelPadding, child: panel),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniInfo extends StatelessWidget {
  const _MiniInfo({required this.room, required this.onOpen});

  final Room room;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Column(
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
          text: room.startAt == null ? 'زمان اعلام می‌شود' : '${Fa.weekday(room.startAt)} ${Fa.time(room.startAt)}',
        ),
        const SizedBox(height: 4),
        _MiniLine(text: room.isFree ? 'رایگان' : Fa.toman(room.entryFee)),
        const SizedBox(height: 4),
        _MiniLine(text: room.hasPrize ? Fa.toman(room.prizePool) : room.payoutModelLabel, gold: room.hasPrize),
        const SizedBox(height: 6),
        KzButton(
          label: room.isRegistered ? 'ورود به روم' : 'مشاهده',
          size: KzButtonSize.small,
          variant: room.isRegistered ? KzButtonVariant.success : KzButtonVariant.primary,
          onPressed: onOpen,
        ),
      ],
    );
  }
}

/// Room-type chip drawn over room art: the team-format icon in a dark circle, announced by its Persian [label].
class RoomFormatChip extends StatelessWidget {
  const RoomFormatChip({super.key, required this.format, required this.label, this.size = 24, this.iconSize = 15});

  final KzTeamFormat format;
  final String label;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      child: ExcludeSemantics(
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0x99101012),
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0x33FFFFFF), width: 0.75),
          ),
          child: KzTeamFormatIcon(
            key: ValueKey('room-type-icon-${format.name}'),
            format: format,
            size: iconSize,
            color: KzColors.text,
          ),
        ),
      ),
    );
  }
}

/// The bottom edge of an [imageHeight]-tall image, blurred, fading in from transparent at its top.
class _SeamBlur extends StatelessWidget {
  const _SeamBlur({required this.imageHeight, required this.filter, required this.child});

  final double imageHeight;
  final ui.ImageFilter filter;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (rect) => const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00FFFFFF), Color(0xFFFFFFFF)],
        ).createShader(rect),
        child: ImageFiltered(
          imageFilter: filter,
          child: OverflowBox(
            alignment: Alignment.bottomCenter,
            minHeight: imageHeight,
            maxHeight: imageHeight,
            child: child,
          ),
        ),
      ),
    );
  }
}

ui.ImageFilter _blur(double scale) =>
    ui.ImageFilter.blur(sigmaX: 2.5 * scale, sigmaY: 3 * scale, tileMode: TileMode.clamp);

final _bleedBlur = _blur(1);

/// The bottom [sourceRows] of an [imageHeight]-tall image, mirrored and stretched down to fill this box,
/// blurred, and faded out so the image appears to pour into the glass panel underneath.
class _ImageBleed extends StatelessWidget {
  const _ImageBleed({required this.imageHeight, required this.sourceRows, required this.filter, required this.child});

  final double imageHeight;
  final double sourceRows;
  final ui.ImageFilter filter;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final stretch = constraints.maxHeight / sourceRows;
        // y' = stretch * (imageHeight - y): the image's bottom row lands on this box's top edge.
        final transform = Matrix4.translationValues(0, stretch * imageHeight, 0)
          ..multiply(Matrix4.diagonal3Values(1, -stretch, 1));
        return ClipRect(
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (rect) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0, 0.4, 1],
              colors: [Color(0xFFFFFFFF), Color(0xB3FFFFFF), Color(0x00FFFFFF)],
            ).createShader(rect),
            child: ImageFiltered(
              imageFilter: filter,
              child: OverflowBox(
                alignment: Alignment.topCenter,
                minHeight: imageHeight,
                maxHeight: imageHeight,
                child: Transform(transform: transform, child: child),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Glass edge for the info panel: side and bottom lines only, fading in from the open top edge.
class _OpenTopEdgePainter extends CustomPainter {
  const _OpenTopEdgePainter({required this.radius, required this.fadeIn});

  final double radius;
  final double fadeIn;

  @override
  void paint(Canvas canvas, Size size) {
    const w = 0.75;
    final rect = Offset.zero & size;
    final inner = rect.deflate(w / 2);
    final r = radius - w / 2;
    final path = Path()
      ..moveTo(inner.left, 0)
      ..lineTo(inner.left, inner.bottom - r)
      ..arcToPoint(Offset(inner.left + r, inner.bottom), radius: Radius.circular(r), clockwise: false)
      ..lineTo(inner.right - r, inner.bottom)
      ..arcToPoint(Offset(inner.right, inner.bottom - r), radius: Radius.circular(r), clockwise: false)
      ..lineTo(inner.right, 0);
    final fade = (fadeIn / size.height).clamp(0.0, 1.0);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: [0, fade],
        colors: const [Color(0x00FFFFFF), KzColors.edge],
      ).createShader(rect);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_OpenTopEdgePainter old) => old.radius != radius || old.fadeIn != fadeIn;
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
